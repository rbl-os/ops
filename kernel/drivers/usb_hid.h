#ifndef RBOS_DRIVERS_USB_HID_H
#define RBOS_DRIVERS_USB_HID_H

#include <stdint.h>

#include "virtio_input.h"

#define USB_HID_MAX_DEVICES 4u
#define USB_HID_MAX_REPORT_BYTES 64u

int usb_hid_probe(void);
int usb_hid_ready(void);
int usb_hid_selftest(void);
int usb_hid_device_count(void);
int usb_hid_poll_event(struct virtio_input_event *event);

#endif
