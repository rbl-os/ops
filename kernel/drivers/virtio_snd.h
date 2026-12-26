#ifndef RBOS_DRIVERS_VIRTIO_SND_H
#define RBOS_DRIVERS_VIRTIO_SND_H

#include <stdint.h>

#define VIRTIO_SND_VQ_CONTROL 0u
#define VIRTIO_SND_VQ_EVENT 1u
#define VIRTIO_SND_VQ_TX 2u
#define VIRTIO_SND_VQ_RX 3u

#define VIRTIO_SND_R_PCM_INFO 0x0100u
#define VIRTIO_SND_R_PCM_SET_PARAMS 0x0101u
#define VIRTIO_SND_R_PCM_PREPARE 0x0102u
#define VIRTIO_SND_R_PCM_RELEASE 0x0103u
#define VIRTIO_SND_R_PCM_START 0x0104u
#define VIRTIO_SND_R_PCM_STOP 0x0105u

#define VIRTIO_SND_S_OK 0x8000u
#define VIRTIO_SND_S_BAD_MSG 0x8001u
#define VIRTIO_SND_S_NOT_SUPP 0x8002u
#define VIRTIO_SND_S_IO_ERR 0x8003u

#define VIRTIO_SND_D_OUTPUT 0u
#define VIRTIO_SND_D_INPUT 1u

#define VIRTIO_SND_PCM_FMT_S16 5u
#define VIRTIO_SND_PCM_RATE_48000 7u

#define VIRTIO_SND_PCM_CHANNELS 2u
#define VIRTIO_SND_PCM_BUFFER_BYTES 4096u
#define VIRTIO_SND_PCM_PERIOD_BYTES 1024u

int virtio_snd_probe(void);
int virtio_snd_selftest(void);
int virtio_snd_ready(void);
uint32_t virtio_snd_stream_count(void);
uint32_t virtio_snd_jack_count(void);
uint32_t virtio_snd_chmap_count(void);
int virtio_snd_pcm_write(uint32_t stream_id, const void *data, uint32_t bytes);

#endif
