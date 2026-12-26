#include "virtio_snd.h"
#include "memutil.h"
#include "pci.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_SOUND 25u

#define VIRTIO_SND_CTRL_STATUS_SIZE sizeof(struct virtio_snd_hdr)

struct virtio_snd_config {
    uint32_t jacks;
    uint32_t streams;
    uint32_t chmaps;
    uint32_t controls;
} __attribute__((packed));

struct virtio_snd_hdr {
    uint32_t code;
} __attribute__((packed));

struct virtio_snd_query_info {
    struct virtio_snd_hdr hdr;
    uint32_t start_id;
    uint32_t count;
    uint32_t size;
} __attribute__((packed));

struct virtio_snd_pcm_hdr {
    struct virtio_snd_hdr hdr;
    uint32_t stream_id;
} __attribute__((packed));

struct virtio_snd_pcm_info {
    uint32_t hda_fn_nid;
    uint32_t features;
    uint64_t formats;
    uint64_t rates;
    uint8_t direction;
    uint8_t channels_min;
    uint8_t channels_max;
    uint8_t padding[5];
} __attribute__((packed));

struct virtio_snd_pcm_set_params {
    struct virtio_snd_pcm_hdr hdr;
    uint32_t buffer_bytes;
    uint32_t period_bytes;
    uint32_t features;
    uint8_t channels;
    uint8_t format;
    uint8_t rate;
    uint8_t padding;
} __attribute__((packed));

struct virtio_snd_pcm_xfer {
    uint32_t stream_id;
} __attribute__((packed));

struct virtio_snd_pcm_status {
    uint32_t status;
    uint32_t latency_bytes;
} __attribute__((packed));

struct virtio_snd_state {
    struct virtio_dev device;
    struct virtqueue control_queue;
    struct virtqueue tx_queue;
    uint32_t jacks;
    uint32_t streams;
    uint32_t chmaps;
    uint32_t buffer_bytes;
    uint32_t period_bytes;
    uint32_t tx_bytes;
    uint32_t latency_bytes;
    uint8_t format;
    uint8_t rate;
    uint8_t channels;
    uint8_t stream_id;
    int ready;
};

static struct virtio_snd_state snd;

static uint32_t checksum32(const uint8_t *data, uint32_t length)
{
    uint32_t hash = 2166136261u;

    for (uint32_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

int virtio_snd_ready(void)
{
    return snd.ready;
}

uint32_t virtio_snd_stream_count(void)
{
    return snd.streams;
}

uint32_t virtio_snd_jack_count(void)
{
    return snd.jacks;
}

uint32_t virtio_snd_chmap_count(void)
{
    return snd.chmaps;
}

static int snd_status(const void *response)
{
    uint32_t code = ((const struct virtio_snd_hdr *)response)->code;

    return code == VIRTIO_SND_S_OK ? 0 : (int)code;
}

static int snd_control(const void *request, uint32_t request_length,
                       void *response, uint32_t response_length)
{
    struct virtq_buffer buffers[2];
    uint32_t used_length = 0;

    if (snd.ready == 0 || request == 0 || response == 0 ||
        request_length == 0 ||
        response_length < VIRTIO_SND_CTRL_STATUS_SIZE) {
        return -1;
    }

    memset(response, 0, response_length);

    buffers[0].addr = (uint64_t)(uintptr_t)request;
    buffers[0].len = request_length;
    buffers[0].flags = 0;

    buffers[1].addr = (uint64_t)(uintptr_t)response;
    buffers[1].len = response_length;
    buffers[1].flags = VIRTQ_DESC_F_WRITE;

    if (virtio_send(&snd.control_queue, buffers, 2, &used_length) != 0) {
        return -1;
    }
    if (used_length < VIRTIO_SND_CTRL_STATUS_SIZE) {
        return -1;
    }

    return 0;
}

static int snd_pcm_info(uint32_t stream_id,
                        struct virtio_snd_pcm_info *info)
{
    struct virtio_snd_query_info request;
    uint8_t response[sizeof(struct virtio_snd_hdr) +
                     sizeof(struct virtio_snd_pcm_info)];

    if (info == 0) {
        return -1;
    }

    memset(&request, 0, sizeof(request));
    request.hdr.code = VIRTIO_SND_R_PCM_INFO;
    request.start_id = stream_id;
    request.count = 1;
    request.size = (uint32_t)sizeof(struct virtio_snd_pcm_info);

    if (snd_control(&request, sizeof(request), response,
                    sizeof(response)) != 0) {
        return -1;
    }
    if (snd_status(response) != 0) {
        return -1;
    }

    memcpy(info, response + sizeof(struct virtio_snd_hdr), sizeof(*info));
    return 0;
}

static int snd_set_params(uint32_t stream_id, uint32_t buffer_bytes,
                          uint32_t period_bytes, uint8_t channels,
                          uint8_t format, uint8_t rate)
{
    struct virtio_snd_pcm_set_params request;
    struct virtio_snd_hdr response;

    if (buffer_bytes == 0 || period_bytes == 0 ||
        (buffer_bytes % period_bytes) != 0) {
        return -1;
    }

    memset(&request, 0, sizeof(request));
    request.hdr.hdr.code = VIRTIO_SND_R_PCM_SET_PARAMS;
    request.hdr.stream_id = stream_id;
    request.buffer_bytes = buffer_bytes;
    request.period_bytes = period_bytes;
    request.features = 0;
    request.channels = channels;
    request.format = format;
    request.rate = rate;

    if (snd_control(&request, sizeof(request), &response,
                    sizeof(response)) != 0) {
        return -1;
    }

    return snd_status(&response) == 0 ? 0 : -1;
}

static int snd_stream_command(uint32_t code, uint32_t stream_id)
{
    struct virtio_snd_pcm_hdr request;
    struct virtio_snd_hdr response;

    memset(&request, 0, sizeof(request));
    request.hdr.code = code;
    request.stream_id = stream_id;

    if (snd_control(&request, sizeof(request), &response,
                    sizeof(response)) != 0) {
        return -1;
    }

    return snd_status(&response) == 0 ? 0 : -1;
}

static int snd_tx_submit(const void *message, uint32_t message_length,
                         struct virtio_snd_pcm_status *status,
                         uint16_t *head_out)
{
    struct virtq_buffer buffers[2];

    if (message == 0 || message_length == 0 || status == 0 ||
        head_out == 0) {
        return -1;
    }

    memset(status, 0, sizeof(*status));

    buffers[0].addr = (uint64_t)(uintptr_t)message;
    buffers[0].len = message_length;
    buffers[0].flags = 0;

    buffers[1].addr = (uint64_t)(uintptr_t)status;
    buffers[1].len = (uint32_t)sizeof(*status);
    buffers[1].flags = VIRTQ_DESC_F_WRITE;

    return virtqueue_submit(&snd.tx_queue, buffers, 2, head_out);
}

int virtio_snd_pcm_write(uint32_t stream_id, const void *data,
                         uint32_t bytes)
{
    struct {
        struct virtio_snd_pcm_xfer xfer;
        uint8_t payload[VIRTIO_SND_PCM_PERIOD_BYTES];
    } __attribute__((packed)) message;
    struct virtio_snd_pcm_status status;
    uint16_t head = 0;
    uint32_t used_length = 0;

    if (snd.ready == 0 || data == 0 || bytes == 0) {
        return -1;
    }
    if (stream_id >= snd.streams) {
        return -1;
    }
    if (bytes > sizeof(message.payload)) {
        bytes = (uint32_t)sizeof(message.payload);
    }

    message.xfer.stream_id = stream_id;
    memcpy(message.payload, data, bytes);

    if (snd_tx_submit(&message,
                      (uint32_t)(sizeof(message.xfer) + bytes),
                      &status, &head) != 0) {
        return -1;
    }

    if (virtqueue_wait(&snd.tx_queue, head, 2, &used_length) != 0) {
        return -1;
    }
    if (used_length < sizeof(status) ||
        status.status != VIRTIO_SND_S_OK) {
        return -1;
    }

    snd.tx_bytes += bytes;
    snd.latency_bytes = status.latency_bytes;

    return (int)bytes;
}

int virtio_snd_probe(void)
{
    struct pci_device pci;

    memset(&snd, 0, sizeof(snd));

    if (pci_find_virtio(VIRTIO_ID_SOUND, &pci) != 0) {
        return 1;
    }

    if (virtio_pci_init(&snd.device, &pci) != 0) {
        return -1;
    }
    if (virtio_begin(&snd.device) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&snd.device, VIRTIO_SND_VQ_CONTROL,
                           &snd.control_queue) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&snd.device, VIRTIO_SND_VQ_TX,
                           &snd.tx_queue) != 0) {
        return -1;
    }

    snd.jacks = virtio_read32(snd.device.device_cfg, 0);
    snd.streams = virtio_read32(snd.device.device_cfg, 4);
    snd.chmaps = virtio_read32(snd.device.device_cfg, 8);

    if (snd.streams == 0) {
        return -1;
    }

    if (virtio_finish(&snd.device) != 0) {
        return -1;
    }

    snd.buffer_bytes = VIRTIO_SND_PCM_BUFFER_BYTES;
    snd.period_bytes = VIRTIO_SND_PCM_PERIOD_BYTES;
    snd.format = VIRTIO_SND_PCM_FMT_S16;
    snd.rate = VIRTIO_SND_PCM_RATE_48000;
    snd.channels = VIRTIO_SND_PCM_CHANNELS;
    snd.stream_id = 0;
    snd.ready = 1;

    return 0;
}

int virtio_snd_selftest(void)
{
    struct virtio_snd_pcm_info info;
    struct {
        struct virtio_snd_pcm_xfer xfer;
        uint8_t payload[VIRTIO_SND_PCM_PERIOD_BYTES];
    } __attribute__((packed)) message;
    struct virtio_snd_pcm_status status;
    uint16_t head = 0;
    uint32_t used_length = 0;
    uint32_t payload_length;
    uint32_t payload_checksum;

    if (snd.ready == 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL not_ready\n");
        return -1;
    }
    if (snd.streams == 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL no_streams\n");
        return -1;
    }

    if (snd_pcm_info(snd.stream_id, &info) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL pcm_info\n");
        return -1;
    }
    if (info.direction != VIRTIO_SND_D_OUTPUT) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL not_output\n");
        return -1;
    }
    if ((info.formats & (1ULL << VIRTIO_SND_PCM_FMT_S16)) == 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL fmt_s16\n");
        return -1;
    }
    if ((info.rates & (1ULL << VIRTIO_SND_PCM_RATE_48000)) == 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL rate_48000\n");
        return -1;
    }
    if (info.channels_min > snd.channels ||
        info.channels_max < snd.channels) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL channels\n");
        return -1;
    }

    serial_puts("RBOS_L4_VIRTIO_SND_PCM_OK STREAM=");
    serial_write_hex(snd.stream_id);
    serial_puts(" DIR=OUT FORMATS=");
    serial_write_hex(info.formats);
    serial_puts(" RATES=");
    serial_write_hex(info.rates);
    serial_puts(" CHANNELS_MIN=");
    serial_write_hex(info.channels_min);
    serial_puts(" CHANNELS_MAX=");
    serial_write_hex(info.channels_max);
    serial_puts("\n");

    if (snd_set_params(snd.stream_id, snd.buffer_bytes, snd.period_bytes,
                       snd.channels, snd.format, snd.rate) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL set_params\n");
        return -1;
    }
    if (snd_stream_command(VIRTIO_SND_R_PCM_PREPARE,
                           snd.stream_id) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL prepare\n");
        return -1;
    }
    if (snd_stream_command(VIRTIO_SND_R_PCM_START,
                           snd.stream_id) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL start\n");
        return -1;
    }

    message.xfer.stream_id = snd.stream_id;
    for (uint32_t index = 0; index < snd.period_bytes; ++index) {
        message.payload[index] =
            (uint8_t)((index * 29u + 7u) & 0xFFu);
    }
    payload_length = snd.period_bytes;
    payload_checksum = checksum32(message.payload, payload_length);

    if (snd_tx_submit(&message,
                      (uint32_t)(sizeof(message.xfer) + payload_length),
                      &status, &head) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL tx_submit\n");
        return -1;
    }

    if (snd_stream_command(VIRTIO_SND_R_PCM_STOP,
                           snd.stream_id) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL stop\n");
        return -1;
    }
    if (snd_stream_command(VIRTIO_SND_R_PCM_RELEASE,
                           snd.stream_id) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL release\n");
        return -1;
    }

    if (virtqueue_wait(&snd.tx_queue, head, 2, &used_length) != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL tx_completion\n");
        return -1;
    }
    if (used_length < sizeof(status)) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL tx_status_size\n");
        return -1;
    }
    if (status.status != VIRTIO_SND_S_OK) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL tx_status\n");
        return -1;
    }

    snd.tx_bytes += payload_length;
    snd.latency_bytes = status.latency_bytes;

    serial_puts("RBOS_L4_VIRTIO_SND_TX_OK STATUS=");
    serial_write_hex(status.status);
    serial_puts(" BYTES=");
    serial_write_hex(payload_length);
    serial_puts(" LATENCY=");
    serial_write_hex(status.latency_bytes);
    serial_puts(" CHECKSUM=");
    serial_write_hex(payload_checksum);
    serial_puts("\n");

    serial_puts("RBOS_L4_VIRTIO_SND_OK STREAMS=");
    serial_write_hex(snd.streams);
    serial_puts(" JACKS=");
    serial_write_hex(snd.jacks);
    serial_puts(" CHMAPS=");
    serial_write_hex(snd.chmaps);
    serial_puts(" BUFFER=");
    serial_write_hex(snd.buffer_bytes);
    serial_puts(" PERIOD=");
    serial_write_hex(snd.period_bytes);
    serial_puts(" FORMAT=");
    serial_write_hex(snd.format);
    serial_puts(" RATE=");
    serial_write_hex(snd.rate);
    serial_puts(" CHANNELS=");
    serial_write_hex(snd.channels);
    serial_puts(" TX_BYTES=");
    serial_write_hex(snd.tx_bytes);
    serial_puts("\n");

    return 0;
}
