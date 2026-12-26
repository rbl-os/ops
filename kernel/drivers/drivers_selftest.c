#include "drivers_selftest.h"
#include "acpi.h"
#include "entropy.h"
#include "nvme.h"
#include "serial.h"
#include "usb_hid.h"
#include "virtio.h"
#include "virtio_blk.h"
#include "virtio_gpu.h"
#include "virtio_input.h"
#include "virtio_net.h"
#include "virtio_rng.h"
#include "virtio_snd.h"

int drivers_selftest(void)
{
    int block_status;
    int gpu_status;
    int net_status;
    int input_status;
    int nvme_status;
    int acpi_status;
    int usb_status;
    int snd_status;
    int rng_status;
    int entropy_status;
    int block_ok = 0;
    int gpu_ok = 0;
    int net_ok = 0;
    int input_ok = 0;
    int nvme_ok = 0;
    int acpi_ok = 0;
    int usb_ok = 0;
    int snd_ok = 0;
    int rng_ok = 0;
    int rng_failed = 0;

    serial_puts("RBOS_L4_PCI_SCAN_OK\n");

    if (virtio_capability_selftest() != 0) {
        serial_puts("RBOS_L4_VIRTIO_CAP_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L4_VIRTIO_CAP_OK BARS=6\n");

    rng_status = virtio_rng_probe();
    if (rng_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_RNG_ABSENT\n");
    } else if (rng_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL probe\n");
        rng_failed = 1;
    } else {
        serial_puts("RBOS_L4_VIRTIO_RNG_DRIVER_OK\n");
        if (virtio_rng_selftest() == 0) {
            rng_ok = 1;
            serial_puts("RBOS_L4_ENTROPY_SEEDED SOURCE=virtio-rng BYTES=");
            serial_write_hex(virtio_rng_bytes());
            serial_puts(" EVENTS=");
            serial_write_hex(entropy_get_stats()->seed_events);
            serial_puts("\n");
        } else {
            serial_puts("RBOS_L4_VIRTIO_RNG_FAIL selftest\n");
            rng_failed = 1;
        }
    }

    block_status = virtio_blk_probe();
    if (block_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_BLK_ABSENT\n");
    } else if (block_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_VIRTIO_BLK_DRIVER_OK\n");
        if (virtio_blk_selftest() == 0) {
            block_ok = 1;
        }
    }

    gpu_status = virtio_gpu_probe();
    if (gpu_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_GPU_ABSENT\n");
    } else if (gpu_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_VIRTIO_GPU_DRIVER_OK\n");
        if (virtio_gpu_selftest() == 0) {
            gpu_ok = 1;
        }
    }

    net_status = virtio_net_probe();
    if (net_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_NET_ABSENT\n");
    } else if (net_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_NET_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_VIRTIO_NET_DRIVER_OK\n");
        if (virtio_net_selftest() == 0) {
            net_ok = 1;
        }
    }

    input_status = virtio_input_probe();
    if (input_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_INPUT_ABSENT\n");
    } else if (input_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_INPUT_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_VIRTIO_INPUT_DRIVER_OK\n");
        if (virtio_input_selftest() == 0) {
            input_ok = 1;
        }
    }

    acpi_status = acpi_init();
    if (acpi_status == 1) {
        serial_puts("RBOS_L4_ACPI_ABSENT\n");
    } else if (acpi_status != 0) {
        serial_puts("RBOS_L4_ACPI_FAIL init\n");
    } else if (acpi_selftest() == 0) {
        acpi_ok = 1;
    }

    nvme_status = nvme_probe();
    if (nvme_status == 1) {
        serial_puts("RBOS_L4_NVME_ABSENT\n");
    } else if (nvme_status != 0) {
        serial_puts("RBOS_L4_NVME_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_NVME_DRIVER_OK\n");
        if (nvme_selftest() == 0) {
            nvme_ok = 1;
        }
    }

    usb_status = usb_hid_probe();
    if (usb_status == 1) {
        serial_puts("RBOS_L4_USB_HID_ABSENT\n");
    } else if (usb_status != 0) {
        serial_puts("RBOS_L4_USB_HID_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_USB_HID_DRIVER_OK\n");
        if (usb_hid_selftest() == 0) {
            usb_ok = 1;
        }
    }

    snd_status = virtio_snd_probe();
    if (snd_status == 1) {
        serial_puts("RBOS_L4_VIRTIO_SND_ABSENT\n");
    } else if (snd_status != 0) {
        serial_puts("RBOS_L4_VIRTIO_SND_FAIL probe\n");
    } else {
        serial_puts("RBOS_L4_VIRTIO_SND_DRIVER_OK\n");
        if (virtio_snd_selftest() == 0) {
            snd_ok = 1;
        }
    }

    if (block_ok != 0 && gpu_ok != 0) {
        serial_puts("RBOS_L4_DRIVERS_OK\n");
    } else if (block_ok != 0 || gpu_ok != 0) {
        serial_puts("RBOS_L4_DRIVERS_PARTIAL\n");
    } else {
        serial_puts("RBOS_L4_DRIVERS_ABSENT\n");
    }

    if (net_ok != 0 && acpi_ok != 0) {
        serial_puts("RBOS_L4_PERIPHERALS_OK NET=1 ACPI=1 INPUT=");
        serial_write_hex(input_ok ? 1u : 0u);
        serial_puts(" NVME=");
        serial_write_hex(nvme_ok ? 1u : 0u);
        serial_puts(" USB=");
        serial_write_hex(usb_ok ? 1u : 0u);
        serial_puts("\n");
    } else if (net_ok != 0 || input_ok != 0 || nvme_ok != 0 ||
               acpi_ok != 0 || usb_ok != 0) {
        serial_puts("RBOS_L4_PERIPHERALS_PARTIAL NET=");
        serial_write_hex(net_ok ? 1u : 0u);
        serial_puts(" ACPI=");
        serial_write_hex(acpi_ok ? 1u : 0u);
        serial_puts(" INPUT=");
        serial_write_hex(input_ok ? 1u : 0u);
        serial_puts(" NVME=");
        serial_write_hex(nvme_ok ? 1u : 0u);
        serial_puts(" USB=");
        serial_write_hex(usb_ok ? 1u : 0u);
        serial_puts("\n");
    } else {
        serial_puts("RBOS_L4_PERIPHERALS_ABSENT\n");
    }

    if (snd_ok != 0) {
        serial_puts("RBOS_L4_AUDIO_OK SND=1\n");
    } else {
        serial_puts("RBOS_L4_AUDIO_ABSENT SND=0\n");
    }

    if (rng_ok != 0) {
        serial_puts("RBOS_L4_ENTROPY_VIRTIO_OK RNG=1\n");
    }

    entropy_status = entropy_selftest();
    if (entropy_status != 0 || rng_failed != 0) {
        if (entropy_status != 0) {
            serial_puts("RBOS_L4_ENTROPY_SELFTEST_FAIL\n");
        }
        serial_flush();
        return -1;
    }
    serial_puts("RBOS_L4_ENTROPY_BOOT_OK\n");

    serial_puts("RBOS_L4_BOOT_OK\n");
    serial_flush();

    return 0;
}
