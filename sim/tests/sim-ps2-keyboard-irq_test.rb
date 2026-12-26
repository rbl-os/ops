test "ps2-keyboard-irq: i8042 controller exposes status flags and a draining output buffer"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    expect ctrl.kind to be "i8042"
    expect ctrl.config to be 0
    expect SimPs2Keyboard.controller_status(ctrl) to be 0
    expect SimPs2Keyboard.controller_has_output(ctrl) to be no
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 0
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 0
    set empty to SimPs2Keyboard.controller_read_data(ctrl)
    expect empty.ok to be no
    expect empty.value to be 0
    expect empty.reason to be "empty"
    set ctrl to empty.controller
    set sent to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect sent.ok to be yes
    expect sent.value to be 28
    expect sent.irq to be 0
    set ctrl to sent.controller
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 1
    expect SimPs2Keyboard.controller_status(ctrl) to be 1
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be yes
    expect read.value to be 28
    set ctrl to read.controller
    expect SimPs2Keyboard.controller_has_output(ctrl) to be no
    expect SimPs2Keyboard.controller_status(ctrl) to be 0
end
test "ps2-keyboard-irq: controller commands self-test config and keyboard enable gate the IRQ line"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set self to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_SELF_TEST)
    expect self.ok to be yes
    expect self.response to be PS2_SELFTEST_OK
    set ctrl to self.controller
    expect ctrl.self_test_ok to be yes
    expect SimPs2Keyboard.controller_status(ctrl) to be 13
    set drained to SimPs2Keyboard.controller_read_data(ctrl)
    expect drained.value to be PS2_SELFTEST_OK
    set ctrl to drained.controller
    set iface to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_IFACE_TEST)
    expect iface.response to be PS2_IFACE_OK
    set ctrl to iface.controller
    set iface_read to SimPs2Keyboard.controller_read_data(ctrl)
    expect iface_read.value to be PS2_IFACE_OK
    set ctrl to iface_read.controller
    set cfg_read to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_READ_CONFIG)
    expect cfg_read.reason to be "read_config"
    set ctrl to cfg_read.controller
    expect SimPs2Keyboard.controller_status(ctrl) to be 13
    set cfg_value to SimPs2Keyboard.controller_read_data(ctrl)
    expect cfg_value.value to be 0
    set ctrl to cfg_value.controller
    set cfg_write to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    expect cfg_write.reason to be "pending_config"
    set ctrl to cfg_write.controller
    expect SimPs2Keyboard.controller_status(ctrl) to be 14
    set cfg_apply to SimPs2Keyboard.controller_write_data(ctrl, 1)
    expect cfg_apply.ok to be yes
    expect cfg_apply.reason to be "write_config"
    set ctrl to cfg_apply.controller
    expect ctrl.config to be 1
    expect ctrl.irq_enabled to be yes
    expect ctrl.keyboard_enabled to be yes
    set out_cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_KBD_OUT)
    set ctrl to out_cmd.controller
    set out_data to SimPs2Keyboard.controller_write_data(ctrl, 65)
    expect out_data.reason to be "write_kbd_out"
    expect out_data.controller.irqs to be 1
    set ctrl to out_data.controller
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 1
    expect SimPs2Keyboard.controller_status(ctrl) to be 5
    set out_read to SimPs2Keyboard.controller_read_data(ctrl)
    expect out_read.value to be 65
    set ctrl to out_read.controller
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 0
    set disabled to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_DISABLE_KBD)
    expect disabled.reason to be "keyboard_disabled"
    set ctrl to disabled.controller
    expect ctrl.keyboard_enabled to be no
    expect SimPs2Keyboard.controller_status(ctrl) to be 28
    set blocked to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "keyboard_disabled"
    set ctrl to blocked.controller
    set enabled to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_ENABLE_KBD)
    expect enabled.reason to be "keyboard_enabled"
    set ctrl to enabled.controller
    expect ctrl.keyboard_enabled to be yes
    set bad to SimPs2Keyboard.controller_command(ctrl, 250)
    expect bad.ok to be no
    expect bad.reason to be "bad_command"
    expect bad.controller.dropped to be 2
end
test "ps2-keyboard-irq: init handshake self-tests the controller and enables IRQ1"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect kbd.kind to be "ps2-keyboard"
    expect kbd.init to be yes
    expect kbd.self_test to be yes
    expect kbd.interface_ok to be yes
    expect kbd.config to be 1
    expect kbd.controller.config to be 1
    expect kbd.controller.irq_enabled to be yes
    expect kbd.controller.keyboard_enabled to be yes
    expect kbd.controller.self_test_ok to be yes
    expect SimPs2Keyboard.controller_irq_line(kbd.controller) to be 0
    expect SimPs2Keyboard.keyboard_pending(kbd) to be 0
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.scancode_set to be 2
    expect stats.init to be yes
    expect stats.config to be 1
    expect stats.pending to be 0
    expect stats.irq_line to be 0
end
test "ps2-keyboard-irq: set 2 make and break codes produce letters digits punctuation and text"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set typed to SimPs2Keyboard.keyboard_send_bytes(kbd, [22, 30, 38, 37, 46, 54, 61, 62, 70, 69])
    set decoded to SimPs2Keyboard.keyboard_irq(typed.keyboard)
    expect decoded.count to be 10
    expect decoded.text to be "1234567890"
    expect decoded.events[0].name to be "1"
    expect decoded.events[9].name to be "0"
    set letters to SimPs2Keyboard.keyboard_send_bytes(decoded.keyboard, [28, 50, 33, 240, 28, 28, 35, 36])
    set word to SimPs2Keyboard.keyboard_irq(letters.keyboard)
    expect word.text to be "abcade"
    expect word.events[0].pressed to be yes
    expect word.events[3].pressed to be no
    expect word.events[4].name to be "a"
    expect word.events[6].name to be "e"
    set shifted_input to SimPs2Keyboard.keyboard_send_bytes(word.keyboard, [18, 51, 240, 18, 36, 75, 75, 68])
    set hello to SimPs2Keyboard.keyboard_irq(shifted_input.keyboard)
    expect hello.text to be "Hello"
    expect hello.events[1].shift to be yes
    expect hello.events[2].name to be "left_shift"
    expect hello.events[2].pressed to be no
    set control_input to SimPs2Keyboard.keyboard_send_bytes(hello.keyboard, [41, 90, 102, 13, 118])
    set control to SimPs2Keyboard.keyboard_irq(control_input.keyboard)
    expect control.text to be " \n\t"
    expect control.events[0].name to be "space"
    expect control.events[1].name to be "enter"
    expect control.events[2].name to be "backspace"
    expect control.events[2].text to be ""
    expect control.events[3].name to be "tab"
    expect control.events[4].name to be "escape"
end
test "ps2-keyboard-irq: shift caps ctrl alt and lock keys update modifiers and shifted text"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set punct to SimPs2Keyboard.keyboard_send_bytes(kbd, [18, 22, 14, 78, 85, 84, 91, 93, 76, 82, 65, 73, 74])
    set marks to SimPs2Keyboard.keyboard_irq(punct.keyboard)
    expect marks.text to be "!~_+{}|:\"<>?"
    expect marks.events[1].text to be "!"
    expect marks.events[3].text to be "_"
    set ctrl to SimPs2Keyboard.keyboard_send_bytes(marks.keyboard, [240, 18, 20, 28])
    set ctrl_ev to SimPs2Keyboard.keyboard_irq(ctrl.keyboard)
    expect ctrl_ev.text to be ""
    expect ctrl_ev.events[2].ctrl to be yes
    expect ctrl_ev.events[2].text to be ""
    set release_ctrl to SimPs2Keyboard.keyboard_send_bytes(ctrl_ev.keyboard, [240, 20, 28])
    set after_ctrl to SimPs2Keyboard.keyboard_irq(release_ctrl.keyboard)
    expect after_ctrl.text to be "a"
    expect after_ctrl.keyboard.ctrl to be no
    set alt to SimPs2Keyboard.keyboard_send_bytes(after_ctrl.keyboard, [17, 50])
    set alt_ev to SimPs2Keyboard.keyboard_irq(alt.keyboard)
    expect alt_ev.text to be ""
    expect alt_ev.events[1].alt to be yes
    set release_alt to SimPs2Keyboard.keyboard_send_bytes(alt_ev.keyboard, [240, 17, 50])
    set after_alt to SimPs2Keyboard.keyboard_irq(release_alt.keyboard)
    expect after_alt.text to be "b"
    expect after_alt.keyboard.alt to be no
    set caps_on to SimPs2Keyboard.keyboard_send_bytes(after_alt.keyboard, [88, 28])
    set caps_ev to SimPs2Keyboard.keyboard_irq(caps_on.keyboard)
    expect caps_ev.keyboard.caps to be yes
    expect caps_ev.text to be "A"
    expect caps_ev.keyboard.leds to be KBD_LED_CAPS
    expect caps_ev.keyboard.led_writes > 0 to be yes
    expect caps_ev.keyboard.controller.pending to be ""
    set caps_off to SimPs2Keyboard.keyboard_send_bytes(caps_ev.keyboard, [240, 88, 88, 28])
    set caps_off_ev to SimPs2Keyboard.keyboard_irq(caps_off.keyboard)
    expect caps_off_ev.keyboard.caps to be no
    expect caps_off_ev.text to be "a"
    expect caps_off_ev.keyboard.led_writes > caps_ev.keyboard.led_writes to be yes
    set locks to SimPs2Keyboard.keyboard_send_bytes(caps_off_ev.keyboard, [119, 126])
    set lock_ev to SimPs2Keyboard.keyboard_irq(locks.keyboard)
    expect lock_ev.keyboard.num to be yes
    expect lock_ev.keyboard.scroll to be yes
    expect lock_ev.keyboard.leds to be KBD_LED_SCROLL + KBD_LED_NUM
    expect lock_ev.keyboard.led_writes > caps_off_ev.keyboard.led_writes to be yes
    set mods to SimPs2Keyboard.keyboard_modifiers(lock_ev.keyboard)
    expect mods.shift to be no
    expect mods.ctrl to be no
    expect mods.alt to be no
    expect mods.caps to be no
    expect mods.num to be yes
    expect mods.scroll to be yes
    expect mods.leds to be 3
end
test "ps2-keyboard-irq: extended set 2 navigation keys and extended modifiers decode without text"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set nav to SimPs2Keyboard.keyboard_send_bytes(kbd, [224, 117, 224, 240, 117, 224, 114, 224, 107, 224, 116])
    set nav_ev to SimPs2Keyboard.keyboard_irq(nav.keyboard)
    expect nav_ev.count to be 5
    expect nav_ev.events[0].name to be "up"
    expect nav_ev.events[0].extended to be yes
    expect nav_ev.events[0].pressed to be yes
    expect nav_ev.events[0].text to be ""
    expect nav_ev.events[1].name to be "up"
    expect nav_ev.events[1].pressed to be no
    expect nav_ev.events[2].name to be "down"
    expect nav_ev.events[3].name to be "left"
    expect nav_ev.events[4].name to be "right"
    expect nav_ev.text to be ""
    set others to SimPs2Keyboard.keyboard_send_bytes(nav_ev.keyboard, [224, 108, 224, 105, 224, 112, 224, 113, 224, 125, 224, 122])
    set other_ev to SimPs2Keyboard.keyboard_irq(others.keyboard)
    expect other_ev.events[0].name to be "home"
    expect other_ev.events[1].name to be "end"
    expect other_ev.events[2].name to be "insert"
    expect other_ev.events[3].name to be "delete"
    expect other_ev.events[4].name to be "page_up"
    expect other_ev.events[5].name to be "page_down"
    set rctrl to SimPs2Keyboard.keyboard_send_bytes(other_ev.keyboard, [224, 20, 224, 240, 20])
    set rctrl_ev to SimPs2Keyboard.keyboard_irq(rctrl.keyboard)
    expect rctrl_ev.events[0].name to be "right_ctrl"
    expect rctrl_ev.events[0].ctrl to be yes
    expect rctrl_ev.events[1].ctrl to be no
    expect rctrl_ev.text to be ""
end
test "ps2-keyboard-irq: dual same-function modifiers latch until both sides release"
    import SimPs2Keyboard
    set shift_kbd to SimPs2Keyboard.keyboard_new()
    set shifts to SimPs2Keyboard.keyboard_send_bytes(shift_kbd, [18, 89, 240, 18, 28])
    set shift_ev to SimPs2Keyboard.keyboard_irq(shifts.keyboard)
    expect shift_ev.keyboard.left_shift to be no
    expect shift_ev.keyboard.right_shift to be yes
    expect shift_ev.keyboard.shift to be yes
    expect shift_ev.text to be "A"
    set shift_off to SimPs2Keyboard.keyboard_send_bytes(shift_ev.keyboard, [240, 89, 28])
    set shift_off_ev to SimPs2Keyboard.keyboard_irq(shift_off.keyboard)
    expect shift_off_ev.keyboard.right_shift to be no
    expect shift_off_ev.keyboard.shift to be no
    expect shift_off_ev.text to be "a"
    set ctrl_kbd to SimPs2Keyboard.keyboard_new()
    set ctrls to SimPs2Keyboard.keyboard_send_bytes(ctrl_kbd, [20, 224, 20, 240, 20, 28])
    set ctrl_ev to SimPs2Keyboard.keyboard_irq(ctrls.keyboard)
    expect ctrl_ev.keyboard.left_ctrl to be no
    expect ctrl_ev.keyboard.right_ctrl to be yes
    expect ctrl_ev.keyboard.ctrl to be yes
    expect ctrl_ev.text to be ""
    set ctrl_off to SimPs2Keyboard.keyboard_send_bytes(ctrl_ev.keyboard, [224, 240, 20, 28])
    set ctrl_off_ev to SimPs2Keyboard.keyboard_irq(ctrl_off.keyboard)
    expect ctrl_off_ev.keyboard.ctrl to be no
    expect ctrl_off_ev.text to be "a"
    set alt_kbd to SimPs2Keyboard.keyboard_new()
    set alts to SimPs2Keyboard.keyboard_send_bytes(alt_kbd, [17, 224, 17, 240, 17, 28])
    set alt_ev to SimPs2Keyboard.keyboard_irq(alts.keyboard)
    expect alt_ev.keyboard.left_alt to be no
    expect alt_ev.keyboard.right_alt to be yes
    expect alt_ev.keyboard.alt to be yes
    expect alt_ev.text to be ""
    set alt_off to SimPs2Keyboard.keyboard_send_bytes(alt_ev.keyboard, [224, 240, 17, 28])
    set alt_off_ev to SimPs2Keyboard.keyboard_irq(alt_off.keyboard)
    expect alt_off_ev.keyboard.alt to be no
    expect alt_off_ev.text to be "a"
end
test "ps2-keyboard-irq: set 1 legacy scancodes honor the high-bit break flag and E0 prefix"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new_set(1)
    expect kbd.scancode_set to be 1
    set made to SimPs2Keyboard.keyboard_send_bytes(kbd, [30, 158, 42, 30, 170, 30])
    set made_ev to SimPs2Keyboard.keyboard_irq(made.keyboard)
    expect made_ev.text to be "aAa"
    expect made_ev.events[0].name to be "a"
    expect made_ev.events[1].name to be "a"
    expect made_ev.events[1].pressed to be no
    expect made_ev.events[3].text to be "A"
    expect made_ev.events[4].name to be "left_shift"
    expect made_ev.events[4].pressed to be no
    set extras to SimPs2Keyboard.keyboard_send_bytes(made_ev.keyboard, [3, 57, 28, 14, 224, 72, 224, 80, 224, 75, 224, 77])
    set extras_ev to SimPs2Keyboard.keyboard_irq(extras.keyboard)
    expect extras_ev.events[0].name to be "2"
    expect extras_ev.events[1].name to be "space"
    expect extras_ev.events[2].name to be "enter"
    expect extras_ev.events[3].name to be "backspace"
    expect extras_ev.events[4].name to be "up"
    expect extras_ev.events[5].name to be "down"
    expect extras_ev.events[6].name to be "left"
    expect extras_ev.events[7].name to be "right"
    expect extras_ev.text to be "2 \n"
    set shifted to SimPs2Keyboard.keyboard_send_bytes(extras_ev.keyboard, [42, 3, 170])
    set shifted_ev to SimPs2Keyboard.keyboard_irq(shifted.keyboard)
    expect shifted_ev.text to be "@"
end
test "ps2-keyboard-irq: pause prefix is skipped and unknown scancodes are counted"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set pause to SimPs2Keyboard.keyboard_send_bytes(kbd, [225, 20, 119, 225, 240, 20, 240, 119])
    set pause_ev to SimPs2Keyboard.keyboard_irq(pause.keyboard)
    expect pause_ev.count to be 0
    expect pause_ev.text to be ""
    expect pause_ev.keyboard.unknown to be 0
    expect pause_ev.keyboard.pause_remaining to be 0
    set after_pause to SimPs2Keyboard.keyboard_send_bytes(pause_ev.keyboard, [28])
    set after_ev to SimPs2Keyboard.keyboard_irq(after_pause.keyboard)
    expect after_ev.text to be "a"
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set set1_pause to SimPs2Keyboard.keyboard_send_bytes(set1, [225, 29, 69, 225, 157, 197])
    set set1_pause_ev to SimPs2Keyboard.keyboard_irq(set1_pause.keyboard)
    expect set1_pause_ev.count to be 0
    expect set1_pause_ev.text to be ""
    expect set1_pause_ev.keyboard.unknown to be 0
    set set1_after to SimPs2Keyboard.keyboard_send_bytes(set1_pause_ev.keyboard, [30])
    set set1_after_ev to SimPs2Keyboard.keyboard_irq(set1_after.keyboard)
    expect set1_after_ev.text to be "a"
    set unknown to SimPs2Keyboard.keyboard_send_bytes(after_ev.keyboard, [0])
    set unknown_ev to SimPs2Keyboard.keyboard_irq(unknown.keyboard)
    expect unknown_ev.events[0].name to be "unknown"
    expect unknown_ev.text to be ""
    expect unknown_ev.keyboard.unknown to be 1
end
test "ps2-keyboard-irq: pending scancode raises IRQ1 through the controller and a handler services it"
    import SimPs2Keyboard
    import SimIrqTimer
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set irq to SimIrqTimer.irq_new()
    set reg to SimIrqTimer.irq_register(irq, PS2_IRQ_KEYBOARD, "keyboard")
    expect reg.ok to be yes
    expect reg.vector to be 33
    set irq to reg.controller
    set route to SimIrqTimer.irq_route(irq, PS2_IRQ_KEYBOARD, -1, 0)
    expect route.ok to be yes
    set irq to route.controller
    expect SimIrqTimer.pic_is_masked(irq.pic, PS2_IRQ_KEYBOARD) to be no
    set first to SimPs2Keyboard.keyboard_send(kbd, 18)
    expect first.ok to be yes
    expect first.irq to be 1
    expect first.keyboard.irqs to be 1
    expect SimPs2Keyboard.keyboard_has_irq(first.keyboard) to be 1
    set second to SimPs2Keyboard.keyboard_send(first.keyboard, 28)
    expect second.irq to be 1
    expect second.keyboard.irqs to be 1
    expect SimPs2Keyboard.keyboard_pending(second.keyboard) to be 2
    set raised to SimIrqTimer.irq_raise(irq, PS2_IRQ_KEYBOARD)
    expect raised.ok to be yes
    expect raised.irq to be 1
    expect raised.vector to be 33
    expect raised.handler to be "keyboard"
    expect raised.controller.handlers[PS2_IRQ_KEYBOARD].count to be 1
    set irq to raised.controller
    set serviced to SimPs2Keyboard.keyboard_irq(second.keyboard)
    expect serviced.count to be 2
    expect serviced.text to be "A"
    expect serviced.events[0].name to be "left_shift"
    expect serviced.events[1].name to be "a"
    expect serviced.events[1].text to be "A"
    expect SimPs2Keyboard.keyboard_pending(serviced.keyboard) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(serviced.keyboard) to be 0
    expect serviced.keyboard.handled to be 1
    set completed to SimIrqTimer.irq_complete(irq, PS2_IRQ_KEYBOARD)
    expect completed.ok to be yes
    expect completed.controller.eois to be 1
    expect completed.controller.pic.eois to be 1
    expect SimPs2Keyboard.keyboard_stats(serviced.keyboard).irqs to be 2
end
test "ps2-keyboard-irq: character queue supports read_char read_line and buffer clearing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set typed to SimPs2Keyboard.keyboard_send_bytes(kbd, [67, 43, 90])
    set line_ev to SimPs2Keyboard.keyboard_irq(typed.keyboard)
    expect line_ev.text to be "if\n"
    expect line_ev.keyboard.typed to be "if\n"
    set line to SimPs2Keyboard.keyboard_read_line(line_ev.keyboard)
    expect line.ok to be yes
    expect line.text to be "if\n"
    expect line.keyboard.reads to be 3
    expect SimPs2Keyboard.keyboard_read_line(line.keyboard).ok to be no
    set chars to SimPs2Keyboard.keyboard_send_bytes(line.keyboard, [51, 67])
    set chars_ev to SimPs2Keyboard.keyboard_irq(chars.keyboard)
    expect chars_ev.text to be "hi"
    set h to SimPs2Keyboard.keyboard_read_char(chars_ev.keyboard)
    expect h.ok to be yes
    expect h.text to be "h"
    set i to SimPs2Keyboard.keyboard_read_char(h.keyboard)
    expect i.text to be "i"
    set empty to SimPs2Keyboard.keyboard_read_char(i.keyboard)
    expect empty.ok to be no
    expect empty.text to be ""
    expect empty.reason to be "empty"
    expect empty.keyboard.reads to be 5
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(empty.keyboard)
    expect cleared.queue to be []
    expect cleared.typed to be ""
    expect cleared.events to be []
    expect cleared.last_event to be nothing
    expect SimPs2Keyboard.keyboard_stats(cleared).events to be 0
    expect SimPs2Keyboard.keyboard_stats(cleared).makes to be 5
    expect SimPs2Keyboard.keyboard_stats(cleared).breaks to be 0
    set flushed to SimPs2Keyboard.keyboard_flush(cleared)
    expect flushed.events to be []
    expect flushed.queue to be []
    expect flushed.typed to be ""
    expect flushed.last_event to be nothing
    expect SimPs2Keyboard.keyboard_stats(flushed).events to be 0
end
test "ps2-keyboard-irq: machine wrapper carries the keyboard IRQ vector and port numbers"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    expect machine.kind to be "ps2-keyboard-machine"
    expect machine.irq to be 1
    expect machine.vector to be 33
    expect machine.data_port to be 96
    expect machine.status_port to be 100
    expect machine.command_port to be 100
    expect machine.mouse_irq to be 12
    expect machine.irqs to be 0
    expect machine.keyboard.init to be yes
    expect machine.keyboard.config to be 1
end
test "ps2-keyboard-irq: controller output is single-byte bounded and reports overrun edges"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set cfg_cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    set cfg to SimPs2Keyboard.controller_write_data(cfg_cmd.controller, 1)
    expect cfg.ok to be yes
    set ctrl to cfg.controller
    expect ctrl.irq_enabled to be yes
    set first to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect first.ok to be yes
    expect first.value to be 28
    expect first.irq to be 1
    expect first.controller.irqs to be 1
    set second to SimPs2Keyboard.controller_receive(first.controller, 29)
    expect second.ok to be no
    expect second.reason to be "overrun"
    expect second.value to be 0
    expect second.irq to be 1
    expect second.controller.irqs to be 1
    expect second.controller.overrun to be yes
    expect SimPs2Keyboard.controller_pending_output(second.controller) to be 1
    expect SimPs2Keyboard.controller_status(second.controller) to be 65
    set read to SimPs2Keyboard.controller_read_data(second.controller)
    expect read.value to be 28
    expect read.controller.overrun to be no
    expect SimPs2Keyboard.controller_status(read.controller) to be 0
    set flood to SimPs2Keyboard.controller_new()
    set i to 0
    while i < 1000
        set flood_result to SimPs2Keyboard.controller_receive(flood, i % 256)
        set flood to flood_result.controller
        set i to i + 1
    end
    expect SimPs2Keyboard.controller_pending_output(flood) to be 1
    expect flood.dropped to be 999
    expect flood.overrun to be yes
end
test "ps2-keyboard-irq: byte normalization rejects nil negatives and out of range values"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set bad to SimPs2Keyboard.controller_receive(ctrl, -5)
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.value to be 0
    expect bad.controller.dropped to be 1
    set nil_byte to SimPs2Keyboard.controller_receive(bad.controller, nothing)
    expect nil_byte.ok to be no
    expect nil_byte.reason to be "bad_byte"
    set high to SimPs2Keyboard.controller_receive(nil_byte.controller, 256)
    expect high.ok to be no
    expect high.reason to be "bad_byte"
    set good to SimPs2Keyboard.controller_receive(high.controller, 255)
    expect good.ok to be yes
    expect good.value to be 255
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbad to SimPs2Keyboard.keyboard_decode(kbd, -1)
    expect kbad.ok to be no
    expect kbad.reason to be "bad_byte"
    expect kbad.event to be nothing
    set knil to SimPs2Keyboard.keyboard_decode(kbad.keyboard, nothing)
    expect knil.ok to be no
    expect knil.reason to be "bad_byte"
    set pending to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_WRITE_CONFIG)
    set wbad to SimPs2Keyboard.controller_write_data(pending.controller, -1)
    expect wbad.ok to be no
    expect wbad.reason to be "bad_byte"
    expect wbad.controller.pending to be "write_config"
    expect wbad.controller.config to be 0
    set wok to SimPs2Keyboard.controller_write_data(wbad.controller, 1)
    expect wok.ok to be yes
    expect wok.controller.config to be 1
end
test "ps2-keyboard-irq: LED writes defer while busy and never claim success when disabled"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set busy to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_WRITE_CONFIG)
    set kbd.controller to busy.controller
    set kbd.attest_token to busy.controller.self_test_token
    set press to SimPs2Keyboard.keyboard_send(kbd, 88)
    set pressed to SimPs2Keyboard.keyboard_irq(press.keyboard)
    expect pressed.keyboard.caps to be yes
    expect pressed.keyboard.leds to be 0
    expect pressed.keyboard.led_writes to be 0
    expect pressed.keyboard.led_pending to be yes
    expect pressed.keyboard.controller.config to be 1
    expect pressed.keyboard.controller.pending to be "write_config"
    set finish to SimPs2Keyboard.controller_write_data(pressed.keyboard.controller, 1)
    expect finish.ok to be yes
    expect finish.controller.pending to be ""
    set waiting to pressed.keyboard
    set waiting.controller to finish.controller
    set synced to SimPs2Keyboard.keyboard_sync_leds(waiting)
    expect synced.leds to be KBD_LED_CAPS
    expect synced.led_writes to be 1
    expect synced.led_pending to be no
    expect synced.controller.pending to be ""
    set kbd2 to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disabled to SimPs2Keyboard.controller_command(kbd2.controller, PS2_CMD_DISABLE_KBD)
    set kbd2.controller to disabled.controller
    set decoded to SimPs2Keyboard.keyboard_decode(kbd2, 88)
    expect decoded.keyboard.caps to be yes
    expect decoded.keyboard.leds to be 0
    expect decoded.keyboard.led_writes to be 0
    expect decoded.keyboard.led_pending to be yes
    expect decoded.keyboard.controller.pending to be ""
    set enabled to SimPs2Keyboard.controller_command(decoded.keyboard.controller, PS2_CMD_ENABLE_KBD)
    set wake to decoded.keyboard
    set wake.controller to enabled.controller
    set synced2 to SimPs2Keyboard.keyboard_sync_leds(wake)
    expect synced2.leds to be KBD_LED_CAPS
    expect synced2.led_writes to be 1
    expect synced2.led_pending to be no
end
test "ps2-keyboard-irq: read_line preserves partial lines until the newline arrives"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set typed to SimPs2Keyboard.keyboard_send_bytes(kbd, [28, 50])
    set ev to SimPs2Keyboard.keyboard_irq(typed.keyboard)
    expect ev.text to be "ab"
    set partial to SimPs2Keyboard.keyboard_read_line(ev.keyboard)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    expect partial.text to be ""
    expect length(partial.keyboard.queue) to be 2
    expect partial.keyboard.reads to be 0
    set more to SimPs2Keyboard.keyboard_send_bytes(partial.keyboard, [90])
    set more_ev to SimPs2Keyboard.keyboard_irq(more.keyboard)
    set line to SimPs2Keyboard.keyboard_read_line(more_ev.keyboard)
    expect line.ok to be yes
    expect line.text to be "ab\n"
    expect line.keyboard.reads to be 3
    expect length(line.keyboard.queue) to be 0
    expect SimPs2Keyboard.keyboard_read_line(line.keyboard).reason to be "empty"
end
test "ps2-keyboard-irq: send_bytes reports drops and the inbox is bounded under flood"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disabled to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    set blocked to kbd
    set blocked.controller to disabled.controller
    set refused to SimPs2Keyboard.keyboard_send_bytes(blocked, [28, 50])
    expect refused.ok to be no
    expect refused.dropped to be 2
    expect length(refused.results) to be 2
    expect refused.results[0].ok to be no
    expect refused.results[0].reason to be "keyboard_disabled"
    expect refused.results[1].reason to be "keyboard_disabled"
    set live to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set holder to SimPs2Keyboard.keyboard_send(live, 28)
    set flood to []
    repeat 400 times
        set flood to push(flood, 50)
    end
    set flooded to SimPs2Keyboard.keyboard_send_bytes(holder.keyboard, flood)
    expect flooded.ok to be no
    expect length(flooded.keyboard.inbox) to be 256
    expect flooded.dropped to be 144
    expect flooded.keyboard.dropped to be 144
    expect SimPs2Keyboard.controller_pending_output(flooded.keyboard.controller) to be 1
end
test "ps2-keyboard-irq: controller reset clears state and emits ACK then BAT"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set cfg_cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    set cfg to SimPs2Keyboard.controller_write_data(cfg_cmd.controller, 1)
    set ctrl to cfg.controller
    set disabled to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_DISABLE_KBD)
    set ctrl to disabled.controller
    expect ctrl.keyboard_enabled to be no
    set reset to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_RESET)
    expect reset.ok to be yes
    expect reset.response to be PS2_ACK
    expect reset.reason to be "reset"
    set ctrl to reset.controller
    expect ctrl.config to be 0
    expect ctrl.pending to be ""
    expect ctrl.keyboard_enabled to be yes
    expect ctrl.irq_enabled to be no
    expect ctrl.self_test_ok to be no
    expect ctrl.bat_pending to be yes
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 2
    set ack to SimPs2Keyboard.controller_read_data(ctrl)
    expect ack.value to be PS2_ACK
    expect ack.controller.bat_pending to be no
    expect ack.controller.self_test_ok to be no
    expect SimPs2Keyboard.controller_pending_output(ack.controller) to be 1
    set bat to SimPs2Keyboard.controller_read_data(ack.controller)
    expect bat.value to be PS2_BAT
    expect bat.controller.self_test_ok to be no
    expect SimPs2Keyboard.controller_pending_output(bat.controller) to be 0
    set unsupported to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_WRITE_KBD_IN)
    expect unsupported.ok to be no
    expect unsupported.reason to be "unsupported_command"
end
test "ps2-keyboard-irq: spurious IRQ calls and malformed prefixes do not corrupt state"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set empty to SimPs2Keyboard.keyboard_irq(kbd)
    expect empty.keyboard.handled to be 0
    expect empty.count to be 0
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    expect ext.reason to be "extended"
    expect ext.keyboard.extended to be yes
    set malformed to SimPs2Keyboard.keyboard_decode(ext.keyboard, PS2_PREFIX_PAUSE)
    expect malformed.reason to be "pause"
    expect malformed.keyboard.extended to be yes
    expect malformed.keyboard.pause_remaining to be 7
    set cur to malformed.keyboard
    set i to 0
    while i < 7
        set skipped to SimPs2Keyboard.keyboard_decode(cur, 0)
        set cur to skipped.keyboard
        set i to i + 1
    end
    expect cur.pause_remaining to be 0
    expect cur.unknown to be 7
    expect cur.makes to be 7
    expect cur.breaks to be 0
    expect cur.shift to be no
    expect cur.ctrl to be no
    expect cur.alt to be no
    expect cur.caps to be no
    expect cur.num to be no
    expect cur.scroll to be no
    set after to SimPs2Keyboard.keyboard_decode(cur, 28)
    expect after.ok to be yes
    expect after.event.name to be "a"
    expect after.event.extended to be no
end
test "ps2-keyboard-irq: LED sync defers while the controller output buffer is occupied"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.caps to yes
    set out to SimPs2Keyboard.controller_receive(kbd.controller, 88)
    expect out.ok to be yes
    set kbd.controller to out.controller
    expect SimPs2Keyboard.controller_has_output(kbd.controller) to be yes
    set deferred to SimPs2Keyboard.keyboard_sync_leds(kbd)
    expect deferred.leds to be 0
    expect deferred.led_writes to be 0
    expect deferred.led_pending to be yes
    expect deferred.controller.pending to be ""
    set drained to SimPs2Keyboard.controller_read_data(deferred.controller)
    expect drained.value to be 88
    set ready to deferred
    set ready.controller to drained.controller
    set synced to SimPs2Keyboard.keyboard_sync_leds(ready)
    expect synced.leds to be KBD_LED_CAPS
    expect synced.led_writes to be 1
    expect synced.led_pending to be no
end
test "ps2-keyboard-irq: flush cancels an in-flight controller command and stale output"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set pending to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_WRITE_CONFIG)
    expect pending.controller.pending to be "write_config"
    set out to SimPs2Keyboard.controller_receive(pending.controller, 28)
    expect out.ok to be yes
    set kbd.controller to out.controller
    expect SimPs2Keyboard.controller_pending_output(kbd.controller) to be 1
    set flushed to SimPs2Keyboard.keyboard_flush(kbd)
    expect flushed.controller.pending to be ""
    expect flushed.controller.out to be []
    expect flushed.controller.bat_pending to be no
    expect flushed.controller.last_was_command to be no
    expect SimPs2Keyboard.controller_pending_output(flushed.controller) to be 0
    set write to SimPs2Keyboard.controller_write_data(flushed.controller, 1)
    expect write.ok to be yes
    expect write.reason to be "keyboard_command"
    expect write.controller.pending to be ""
    expect write.controller.config to be 1
end
test "ps2-keyboard-irq: read_line returns one queued line at a time and leaves the remainder"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set typed to SimPs2Keyboard.keyboard_send_bytes(kbd, [28, 90, 50, 90])
    set ev to SimPs2Keyboard.keyboard_irq(typed.keyboard)
    expect ev.text to be "a\nb\n"
    set first to SimPs2Keyboard.keyboard_read_line(ev.keyboard)
    expect first.ok to be yes
    expect first.text to be "a\n"
    expect first.keyboard.reads to be 2
    set second to SimPs2Keyboard.keyboard_read_line(first.keyboard)
    expect second.ok to be yes
    expect second.text to be "b\n"
    expect second.keyboard.reads to be 4
    set empty to SimPs2Keyboard.keyboard_read_line(second.keyboard)
    expect empty.ok to be no
    expect empty.reason to be "empty"
end
test "ps2-keyboard-irq: set 1 extended break uses the high-bit flag without phantom make events"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new_set(1)
    set nav to SimPs2Keyboard.keyboard_send_bytes(kbd, [224, 75, 224, 203])
    set nav_ev to SimPs2Keyboard.keyboard_irq(nav.keyboard)
    expect nav_ev.count to be 2
    expect nav_ev.events[0].name to be "left"
    expect nav_ev.events[0].pressed to be yes
    expect nav_ev.events[0].extended to be yes
    expect nav_ev.events[1].name to be "left"
    expect nav_ev.events[1].pressed to be no
    expect nav_ev.events[1].extended to be yes
    expect nav_ev.text to be ""
end
test "ps2-keyboard-irq: lone pause prefixes resync so the next real key is recovered"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set lone to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_PAUSE)
    expect lone.reason to be "pause"
    expect lone.keyboard.pause_remaining to be 7
    set recovered to SimPs2Keyboard.keyboard_decode(lone.keyboard, 28)
    expect recovered.ok to be yes
    expect recovered.event.name to be "a"
    expect recovered.text to be "a"
    expect recovered.keyboard.pause_remaining to be 0
    expect length(recovered.keyboard.pause_expected) to be 0
    set partial to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_PAUSE)
    set matched to SimPs2Keyboard.keyboard_decode(partial.keyboard, 20)
    expect matched.reason to be "skipped"
    expect matched.keyboard.pause_remaining to be 6
    set resynced to SimPs2Keyboard.keyboard_decode(matched.keyboard, 28)
    expect resynced.event.name to be "a"
    expect resynced.event.ctrl to be no
    expect resynced.event.text to be "a"
    expect resynced.text to be "a"
    expect length(resynced.events) to be 1
    expect resynced.keyboard.ctrl to be no
    expect resynced.keyboard.left_ctrl to be no
    expect resynced.keyboard.pause_remaining to be 0
    expect length(resynced.keyboard.pause_expected) to be 0
    expect length(resynced.keyboard.pause_buffer) to be 0
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set lone1 to SimPs2Keyboard.keyboard_decode(set1, PS2_PREFIX_PAUSE)
    expect lone1.keyboard.pause_remaining to be 5
    set recovered1 to SimPs2Keyboard.keyboard_decode(lone1.keyboard, 30)
    expect recovered1.event.name to be "a"
    expect recovered1.text to be "a"
    expect recovered1.keyboard.pause_remaining to be 0
end
test "ps2-keyboard-irq: clear_buffer resets partial parser state"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set brk to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_BREAK_SET2)
    expect brk.keyboard.break_pending to be yes
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(brk.keyboard)
    expect cleared.break_pending to be no
    expect cleared.extended to be no
    expect cleared.pause_remaining to be 0
    expect length(cleared.pause_expected) to be 0
    set key to SimPs2Keyboard.keyboard_decode(cleared, 28)
    expect key.ok to be yes
    expect key.event.name to be "a"
    expect key.event.pressed to be yes
    expect key.text to be "a"
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    expect ext.keyboard.extended to be yes
    set cleared_ext to SimPs2Keyboard.keyboard_clear_buffer(ext.keyboard)
    expect cleared_ext.extended to be no
    set after_ext to SimPs2Keyboard.keyboard_decode(cleared_ext, 28)
    expect after_ext.event.name to be "a"
    expect after_ext.event.extended to be no
    set paused to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_PAUSE)
    expect paused.keyboard.pause_remaining to be 7
    set cleared_pause to SimPs2Keyboard.keyboard_clear_buffer(paused.keyboard)
    expect cleared_pause.pause_remaining to be 0
    expect length(cleared_pause.pause_expected) to be 0
    set after_pause to SimPs2Keyboard.keyboard_decode(cleared_pause, 28)
    expect after_pause.event.name to be "a"
end
test "ps2-keyboard-irq: controller reset responses are consumed instead of decoded as keys"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set reset to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_RESET)
    expect reset.ok to be yes
    expect reset.reason to be "reset"
    set kbd.controller to reset.controller
    set drained to SimPs2Keyboard.keyboard_irq(kbd)
    expect drained.count to be 0
    expect drained.text to be ""
    expect length(drained.events) to be 0
    expect drained.keyboard.unknown to be 0
    expect SimPs2Keyboard.controller_pending_output(drained.keyboard.controller) to be 0
    set press to SimPs2Keyboard.keyboard_send(drained.keyboard, 28)
    expect press.ok to be yes
    set after to SimPs2Keyboard.keyboard_irq(press.keyboard)
    expect after.count to be 1
    expect after.text to be "a"
    expect after.keyboard.unknown to be 0
end
test "ps2-keyboard-irq: keypad digits and operators decode in both scancode sets"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set digits to SimPs2Keyboard.keyboard_send_bytes(kbd, [105, 114, 122, 107, 115, 116, 108, 117, 125, 112])
    set digits_ev to SimPs2Keyboard.keyboard_irq(digits.keyboard)
    expect digits_ev.text to be "1234567890"
    expect digits_ev.events[0].name to be "keypad_1"
    expect digits_ev.events[9].name to be "keypad_0"
    set ops to SimPs2Keyboard.keyboard_send_bytes(digits_ev.keyboard, [113, 121, 123, 124])
    set ops_ev to SimPs2Keyboard.keyboard_irq(ops.keyboard)
    expect ops_ev.text to be ".+-*"
    expect ops_ev.events[0].name to be "keypad_decimal"
    expect ops_ev.events[1].name to be "keypad_add"
    expect ops_ev.events[2].name to be "keypad_sub"
    expect ops_ev.events[3].name to be "keypad_mul"
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set numlock to SimPs2Keyboard.keyboard_send_bytes(set1, [69])
    set num_ev to SimPs2Keyboard.keyboard_irq(numlock.keyboard)
    expect num_ev.keyboard.num to be yes
    set kp1 to SimPs2Keyboard.keyboard_send_bytes(num_ev.keyboard, [79, 80, 81, 83])
    set kp1_ev to SimPs2Keyboard.keyboard_irq(kp1.keyboard)
    expect kp1_ev.text to be "123."
    expect kp1_ev.events[0].name to be "keypad_1"
    expect kp1_ev.events[3].name to be "keypad_decimal"
end
test "ps2-keyboard-irq: shifted keypad keys emit text in both scancode sets"
    import SimPs2Keyboard
    set set2 to SimPs2Keyboard.keyboard_new_set(2)
    set s2_sent to SimPs2Keyboard.keyboard_send_bytes(set2, [18, 105, 107, 121, 123, 124, 240, 18])
    set s2_ev to SimPs2Keyboard.keyboard_irq(s2_sent.keyboard)
    expect s2_ev.text to be "14+-*"
    expect s2_ev.events[0].name to be "left_shift"
    expect s2_ev.events[1].name to be "keypad_1"
    expect s2_ev.events[2].name to be "keypad_4"
    expect s2_ev.events[3].name to be "keypad_add"
    expect s2_ev.events[4].name to be "keypad_sub"
    expect s2_ev.events[5].name to be "keypad_mul"
    expect s2_ev.events[1].text to be "1"
    expect s2_ev.events[3].text to be "+"
    expect s2_ev.keyboard.typed to be "14+-*"
    expect s2_ev.keyboard.left_shift to be no

    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set s1_sent to SimPs2Keyboard.keyboard_send_bytes(set1, [42, 79, 76, 78, 74, 55, 83, 170])
    set s1_ev to SimPs2Keyboard.keyboard_irq(s1_sent.keyboard)
    expect s1_ev.text to be "15+-*."
    expect s1_ev.events[0].name to be "left_shift"
    expect s1_ev.events[1].name to be "keypad_1"
    expect s1_ev.events[2].name to be "keypad_5"
    expect s1_ev.events[3].name to be "keypad_add"
    expect s1_ev.events[4].name to be "keypad_sub"
    expect s1_ev.events[5].name to be "keypad_mul"
    expect s1_ev.events[6].name to be "keypad_decimal"
    expect s1_ev.events[1].text to be "1"
    expect s1_ev.keyboard.typed to be "15+-*."
    expect s1_ev.keyboard.left_shift to be no

    set ext1 to SimPs2Keyboard.keyboard_new_set(1)
    set ext_sent to SimPs2Keyboard.keyboard_send_bytes(ext1, [42, 224, 53, 224, 28, 170])
    set ext_ev to SimPs2Keyboard.keyboard_irq(ext_sent.keyboard)
    expect ext_ev.text to be "/\n"
    expect ext_ev.events[0].name to be "left_shift"
    expect ext_ev.events[1].name to be "keypad_div"
    expect ext_ev.events[2].name to be "keypad_enter"
end
test "ps2-keyboard-irq: fractional bytes are rejected instead of truncated"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set bad_recv to SimPs2Keyboard.controller_receive(ctrl, 1.9)
    expect bad_recv.ok to be no
    expect bad_recv.reason to be "bad_byte"
    expect bad_recv.controller.dropped to be 1
    set pending to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_WRITE_CONFIG)
    set bad_write to SimPs2Keyboard.controller_write_data(pending.controller, 2.5)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_byte"
    expect bad_write.controller.pending to be "write_config"
    set push to SimPs2Keyboard.controller_try_push_output(SimPs2Keyboard.controller_new(), 3.2)
    expect push.ok to be no
    expect push.reason to be "bad_byte"
    set kbd to SimPs2Keyboard.keyboard_new()
    set bad_decode to SimPs2Keyboard.keyboard_decode(kbd, 28.7)
    expect bad_decode.ok to be no
    expect bad_decode.reason to be "bad_byte"
    set integral_float to 28 + 0.5 - 0.5
    set ok_integral to SimPs2Keyboard.keyboard_decode(kbd, integral_float)
    expect ok_integral.ok to be yes
    expect ok_integral.event.name to be "a"
    set ok_integral_int to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect ok_integral_int.ok to be yes
    expect ok_integral_int.event.name to be "a"
end
test "ps2-keyboard-irq: invalid scancode sets are flagged instead of silently coerced"
    import SimPs2Keyboard
    set bad to SimPs2Keyboard.keyboard_new_set(3)
    expect bad.set_error to be yes
    expect bad.ok to be no
    expect bad.reason to be "bad_scancode_set"
    set checked_bad to SimPs2Keyboard.keyboard_new_set_checked(3)
    expect checked_bad.ok to be no
    expect checked_bad.reason to be "bad_scancode_set"
    expect checked_bad.keyboard.set_error to be yes
    set checked_nil to SimPs2Keyboard.keyboard_new_set_checked(nothing)
    expect checked_nil.ok to be no
    expect checked_nil.reason to be "bad_scancode_set"
    set checked_one to SimPs2Keyboard.keyboard_new_set_checked(1)
    expect checked_one.ok to be yes
    expect checked_one.keyboard.scancode_set to be 1
    expect checked_one.keyboard.set_error to be no
    set checked_two to SimPs2Keyboard.keyboard_new_set_checked(2)
    expect checked_two.ok to be yes
    expect checked_two.keyboard.scancode_set to be 2
end
test "ps2-keyboard-irq: buffered output is dropped instead of decoded while the keyboard is disabled"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set first to SimPs2Keyboard.keyboard_send(kbd, 28)
    expect length(first.keyboard.inbox) to be 0
    set second to SimPs2Keyboard.keyboard_send(first.keyboard, 50)
    expect length(second.keyboard.inbox) to be 1
    set disabled to SimPs2Keyboard.controller_command(second.keyboard.controller, PS2_CMD_DISABLE_KBD)
    set blocked to second.keyboard
    set blocked.controller to disabled.controller
    expect blocked.dropped to be 0
    set serviced to SimPs2Keyboard.keyboard_irq(blocked)
    expect serviced.ok to be no
    expect serviced.reason to be "keyboard_disabled"
    expect serviced.keyboard.dropped to be 2
    expect serviced.keyboard.controller.dropped to be 2
    expect length(serviced.keyboard.inbox) to be 0
    expect length(serviced.keyboard.controller.out) to be 0
    expect serviced.count to be 0
    expect serviced.text to be ""
end
test "ps2-keyboard-irq: init only succeeds when the full handshake completes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set pre to SimPs2Keyboard.controller_receive(kbd.controller, 1)
    expect pre.ok to be yes
    set kbd.controller to pre.controller
    set failed to SimPs2Keyboard.keyboard_init(kbd)
    expect failed.init to be no
    expect failed.init_reason to be "self_test"
    expect failed.self_test to be no
    expect SimPs2Keyboard.keyboard_stats(failed).init_reason to be "self_test"
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect healthy.init to be yes
    expect healthy.init_reason to be "ok"
end
test "ps2-keyboard-irq: controller aliases status stats and push helpers stay in sync"
    import SimPs2Keyboard
    set a to SimPs2Keyboard.new_controller()
    set b to SimPs2Keyboard.ps2_new()
    expect a.kind to be "i8042"
    expect b.kind to be "i8042"
    set status to SimPs2Keyboard.controller_read_status(a)
    expect status.ok to be yes
    expect status.value to be 0
    expect status.controller.reads to be 1
    set pushed to SimPs2Keyboard.controller_try_push_output(status.controller, 28)
    expect pushed.ok to be yes
    expect pushed.value to be 28
    expect pushed.controller.response_flags[0] to be no
    set stats to SimPs2Keyboard.controller_stats(pushed.controller)
    expect stats.pending_output to be 1
    expect stats.reads to be 1
    expect stats.dropped to be 0
    set overrun to SimPs2Keyboard.controller_try_push_output(pushed.controller, 29)
    expect overrun.ok to be no
    expect overrun.reason to be "overrun"
    expect overrun.controller.dropped to be 1
    set bad_push to SimPs2Keyboard.controller_try_push_output(SimPs2Keyboard.controller_new(), nothing)
    expect bad_push.ok to be no
    expect bad_push.reason to be "bad_byte"
end
test "ps2-keyboard-irq: keyboard_deliver forwards directly or queues while the controller is busy"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set direct to SimPs2Keyboard.keyboard_deliver(kbd, 28)
    expect direct.ok to be yes
    expect direct.reason to be "ok"
    expect direct.value to be 28
    expect SimPs2Keyboard.controller_pending_output(direct.keyboard.controller) to be 1
    set queued to SimPs2Keyboard.keyboard_deliver(direct.keyboard, 50)
    expect queued.ok to be yes
    expect queued.reason to be "queued"
    expect length(queued.keyboard.inbox) to be 1
    set bad to SimPs2Keyboard.keyboard_deliver(queued.keyboard, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.keyboard.dropped to be 1
end
test "ps2-keyboard-irq: send_bytes rejects non-list payloads without crashing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set bad to SimPs2Keyboard.keyboard_send_bytes(kbd, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_bytes"
    expect bad.dropped to be 1
    expect bad.keyboard.dropped to be 1
    expect length(bad.sent) to be 0
    set scalar to SimPs2Keyboard.keyboard_send_bytes(bad.keyboard, 28)
    expect scalar.ok to be no
    expect scalar.reason to be "bad_bytes"
    expect scalar.keyboard.dropped to be 2
    set text to SimPs2Keyboard.keyboard_send_bytes(scalar.keyboard, "abc")
    expect text.ok to be no
    expect text.reason to be "bad_bytes"
end
test "ps2-keyboard-irq: config and keyboard_enabled stay consistent across disable enable and config writes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect kbd.controller.config to be 1
    expect kbd.controller.keyboard_enabled to be yes
    set disabled to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    expect disabled.controller.keyboard_enabled to be no
    expect disabled.controller.config to be 17
    set cfg_read to SimPs2Keyboard.controller_command(disabled.controller, PS2_CMD_READ_CONFIG)
    expect cfg_read.reason to be "read_config"
    set cfg to SimPs2Keyboard.controller_read_data(cfg_read.controller)
    expect cfg.value to be 17
    expect cfg.response to be yes
    set enabled to SimPs2Keyboard.controller_command(cfg.controller, PS2_CMD_ENABLE_KBD)
    expect enabled.controller.keyboard_enabled to be yes
    expect enabled.controller.config to be 1
    set cfg_read2 to SimPs2Keyboard.controller_command(enabled.controller, PS2_CMD_READ_CONFIG)
    set cfg2 to SimPs2Keyboard.controller_read_data(cfg_read2.controller)
    expect cfg2.value to be 1
    set write_cmd to SimPs2Keyboard.controller_command(cfg2.controller, PS2_CMD_WRITE_CONFIG)
    set written to SimPs2Keyboard.controller_write_data(write_cmd.controller, 17)
    expect written.ok to be yes
    expect written.controller.keyboard_enabled to be no
    expect written.controller.config to be 17
    set write_cmd2 to SimPs2Keyboard.controller_command(written.controller, PS2_CMD_WRITE_CONFIG)
    set written2 to SimPs2Keyboard.controller_write_data(write_cmd2.controller, 1)
    expect written2.ok to be yes
    expect written2.controller.keyboard_enabled to be yes
    expect written2.controller.config to be 1
end
test "ps2-keyboard-irq: stale self-test bytes are flushed and cannot spoof initialization"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set poison to SimPs2Keyboard.controller_receive(kbd.controller, PS2_SELFTEST_OK)
    expect poison.ok to be yes
    set kbd.controller to poison.controller
    expect SimPs2Keyboard.controller_has_output(kbd.controller) to be yes
    set failed to SimPs2Keyboard.keyboard_init(kbd)
    expect failed.init to be no
    expect failed.init_reason to be "self_test"
    expect failed.self_test to be no
    expect failed.controller.irq_enabled to be no
    expect failed.controller.keyboard_enabled to be no
    expect failed.controller.config to be 16
    expect failed.config to be 16
    expect SimPs2Keyboard.controller_has_output(failed.controller) to be no
    expect SimPs2Keyboard.controller_pending_output(failed.controller) to be 0
    expect SimPs2Keyboard.controller_status(failed.controller) to be 16
    set blocked to SimPs2Keyboard.keyboard_send(failed, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "keyboard_disabled"
end
test "ps2-keyboard-irq: failed re-initialization clears stale attestation and locks the keyboard"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect healthy.init to be yes
    expect healthy.self_test to be yes
    expect healthy.interface_ok to be yes
    expect healthy.controller.self_test_ok to be yes
    set stale to SimPs2Keyboard.controller_command(healthy.controller, PS2_CMD_WRITE_CONFIG)
    expect stale.controller.pending to be "write_config"
    set healthy.controller to stale.controller
    set failed to SimPs2Keyboard.keyboard_init(healthy)
    expect failed.init to be no
    expect failed.init_reason to be "self_test"
    expect failed.self_test to be no
    expect failed.interface_ok to be no
    expect failed.controller.self_test_ok to be no
    expect failed.controller.irq_enabled to be no
    expect failed.controller.keyboard_enabled to be no
    expect failed.controller.config to be 16
    expect failed.config to be 16
    expect SimPs2Keyboard.controller_status(failed.controller) to be 16
    set stats to SimPs2Keyboard.keyboard_stats(failed)
    expect stats.self_test to be no
    expect stats.interface_ok to be no
    set blocked to SimPs2Keyboard.keyboard_send(failed, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "keyboard_disabled"
end
test "ps2-keyboard-irq: failed initialization fails closed and invalid sets reject decoding"
    import SimPs2Keyboard
    set bad to SimPs2Keyboard.keyboard_new_set(3)
    set failed to SimPs2Keyboard.keyboard_init(bad)
    expect failed.init to be no
    expect failed.init_reason to be "bad_scancode_set"
    expect failed.set_error to be yes
    expect failed.self_test to be no
    expect failed.interface_ok to be no
    expect failed.controller.irq_enabled to be no
    expect failed.controller.keyboard_enabled to be no
    expect failed.controller.config to be 16
    expect failed.config to be 16
    expect SimPs2Keyboard.controller_status(failed.controller) to be 16
    set decoded to SimPs2Keyboard.keyboard_decode(failed, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_scancode_set"
    expect decoded.text to be ""
    expect decoded.event to be nothing
    expect decoded.keyboard.dropped to be 1
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect healthy.init to be yes
    expect healthy.set_error to be no
end
test "ps2-keyboard-irq: machine wrapper sends services and reads through the keyboard lifecycle"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    expect machine.keyboard.init to be yes
    expect machine.irqs to be 0
    expect machine.handled to be 0
    set first to SimPs2Keyboard.keyboard_machine_send(machine, 28)
    expect first.ok to be yes
    expect first.machine.irqs to be 1
    set machine to first.machine
    set second to SimPs2Keyboard.keyboard_machine_send(machine, 50)
    expect second.ok to be yes
    expect second.reason to be "queued"
    expect second.machine.irqs to be 1
    set machine to second.machine
    set serviced to SimPs2Keyboard.keyboard_machine_irq(machine)
    expect serviced.count to be 2
    expect serviced.text to be "ab"
    expect serviced.machine.handled to be 1
    expect serviced.machine.irqs to be 2
    set machine to serviced.machine
    set enter to SimPs2Keyboard.keyboard_machine_send(machine, 90)
    expect enter.machine.irqs to be 3
    set enter_irq to SimPs2Keyboard.keyboard_machine_irq(enter.machine)
    expect enter_irq.text to be "\n"
    expect enter_irq.machine.handled to be 2
    set machine to enter_irq.machine
    set lined to SimPs2Keyboard.keyboard_machine_read_line(machine)
    expect lined.ok to be yes
    expect lined.text to be "ab\n"
    set machine to lined.machine
    set more to SimPs2Keyboard.keyboard_machine_send(machine, 51)
    expect more.machine.irqs to be 4
    set machine to more.machine
    set char_irq to SimPs2Keyboard.keyboard_machine_irq(machine)
    expect char_irq.text to be "h"
    expect char_irq.machine.handled to be 3
    set machine to char_irq.machine
    set ch to SimPs2Keyboard.keyboard_machine_read_char(machine)
    expect ch.ok to be yes
    expect ch.text to be "h"
    set machine to ch.machine
    set stats to SimPs2Keyboard.keyboard_machine_stats(machine)
    expect stats.kind to be "ps2-keyboard-machine"
    expect stats.irqs to be 4
    expect stats.handled to be 3
    expect stats.keyboard.queued to be 0
    set flushed to SimPs2Keyboard.keyboard_machine_flush(machine)
    expect flushed.machine.keyboard.queue to be []
    expect flushed.machine.keyboard.inbox to be []
end
test "ps2-keyboard-irq: machine wrappers reject nil malformed wrong-kind and nested state fail closed"
    import SimPs2Keyboard
    set sent_nil to SimPs2Keyboard.keyboard_machine_send(nothing, 28)
    expect sent_nil.ok to be no
    expect sent_nil.reason to be "bad_machine_state"
    expect sent_nil.machine.kind to be "ps2-keyboard-machine"
    expect sent_nil.machine.bad_state to be yes
    expect sent_nil.machine.keyboard.kind to be "ps2-keyboard"
    expect sent_nil.machine.keyboard.failed_closed to be yes
    expect sent_nil.machine.irqs to be 0
    set irq_nil to SimPs2Keyboard.keyboard_machine_irq(nothing)
    expect irq_nil.ok to be no
    expect irq_nil.reason to be "bad_machine_state"
    expect irq_nil.count to be 0
    expect irq_nil.machine.bad_state to be yes
    set sent_empty to SimPs2Keyboard.keyboard_machine_send({}, 50)
    expect sent_empty.ok to be no
    expect sent_empty.reason to be "bad_machine_state"
    expect sent_empty.machine.bad_state to be yes
    set sent_wrong to SimPs2Keyboard.keyboard_machine_send({kind: "other"}, 28)
    expect sent_wrong.ok to be no
    expect sent_wrong.reason to be "bad_machine_state"
    expect sent_wrong.machine.bad_state to be yes
    set nested to {kind: "ps2-keyboard-machine", keyboard: nothing, irqs: "bad", handled: -1}
    set sent_nested to SimPs2Keyboard.keyboard_machine_send(nested, 28)
    expect sent_nested.ok to be no
    expect sent_nested.reason to be "bad_machine_state"
    expect sent_nested.machine.bad_state to be yes
    expect sent_nested.keyboard.kind to be "ps2-keyboard"
    expect sent_nested.machine.irqs to be 0
    expect sent_nested.machine.handled to be 0
    set serviced_nested to SimPs2Keyboard.keyboard_machine_irq(sent_nested.machine)
    expect serviced_nested.ok to be no
    expect serviced_nested.reason to be "bad_machine_state"
    expect serviced_nested.count to be 0
    set bytes_nil to SimPs2Keyboard.keyboard_machine_send_bytes(nothing, [28, 50])
    expect bytes_nil.ok to be no
    expect bytes_nil.reason to be "bad_machine_state"
    expect length(bytes_nil.results) to be 0
    set char_nil to SimPs2Keyboard.keyboard_machine_read_char(nothing)
    expect char_nil.ok to be no
    expect char_nil.reason to be "bad_machine_state"
    expect char_nil.machine.bad_state to be yes
    set line_nil to SimPs2Keyboard.keyboard_machine_read_line(nothing)
    expect line_nil.ok to be no
    expect line_nil.reason to be "bad_machine_state"
    set flush_nil to SimPs2Keyboard.keyboard_machine_flush(nothing)
    expect flush_nil.ok to be no
    expect flush_nil.reason to be "bad_machine_state"
    expect flush_nil.machine.bad_state to be yes
    set stats_nil to SimPs2Keyboard.keyboard_machine_stats(nothing)
    expect stats_nil.bad_state to be yes
    expect stats_nil.irq to be 1
    expect stats_nil.vector to be 33
    expect stats_nil.irqs to be 0
    expect stats_nil.handled to be 0
    set valid to SimPs2Keyboard.keyboard_machine_new()
    set valid.irqs to "bad"
    set valid.handled to -3
    set valid.vector to "nope"
    set stats_fixed to SimPs2Keyboard.keyboard_machine_stats(valid)
    expect stats_fixed.irqs to be 0
    expect stats_fixed.handled to be 0
    expect stats_fixed.vector to be 33
    expect stats_fixed.bad_state to be no
    expect stats_fixed.keyboard.init to be yes
end
test "ps2-keyboard-irq: machine wrappers recover nested keyboard shapes and replay events"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    set queued to SimPs2Keyboard.keyboard_machine_send_bytes(machine, [225, 20, 28])
    expect queued.ok to be yes
    set serviced to SimPs2Keyboard.keyboard_machine_irq(queued.machine)
    expect serviced.ok to be yes
    expect serviced.count to be 1
    expect serviced.text to be "a"
    expect length(serviced.events) to be 1
    expect serviced.events[0].name to be "a"
    expect serviced.events[0].pressed to be yes
    expect serviced.events[0].text to be "a"
    expect serviced.machine.handled to be 1
    expect serviced.keyboard.ctrl to be no
    expect serviced.keyboard.left_ctrl to be no
    set partial to {kind: "ps2-keyboard-machine", keyboard: {kind: "ps2-keyboard"}, irqs: 2, handled: 1}
    set sent_partial to SimPs2Keyboard.keyboard_machine_send(partial, 28)
    expect sent_partial.ok to be no
    expect sent_partial.reason to be "bad_scancode_set"
    expect sent_partial.keyboard.kind to be "ps2-keyboard"
    expect sent_partial.keyboard.controller.kind to be "i8042"
    expect sent_partial.machine.irqs to be 2
    expect sent_partial.machine.handled to be 1
    set wrong_nested to {kind: "ps2-keyboard-machine", keyboard: {kind: "other"}, irqs: 5, handled: 4}
    set char_wrong to SimPs2Keyboard.keyboard_machine_read_char(wrong_nested)
    expect char_wrong.ok to be no
    expect char_wrong.reason to be "bad_machine_state"
    expect char_wrong.keyboard.kind to be "ps2-keyboard"
    expect char_wrong.keyboard.failed_closed to be yes
    expect char_wrong.machine.bad_state to be yes
    expect char_wrong.machine.irqs to be 5
    expect char_wrong.machine.handled to be 4
    set list_nested to {kind: "ps2-keyboard-machine", keyboard: ["bad"], irqs: 3, handled: 2}
    set flush_list to SimPs2Keyboard.keyboard_machine_flush(list_nested)
    expect flush_list.ok to be no
    expect flush_list.reason to be "bad_machine_state"
    expect flush_list.keyboard.kind to be "ps2-keyboard"
    expect flush_list.machine.bad_state to be yes
    expect flush_list.machine.irqs to be 3
    expect flush_list.machine.handled to be 2
    set stats_list to SimPs2Keyboard.keyboard_machine_stats([1, 2, 3])
    expect stats_list.kind to be "ps2-keyboard-machine"
    expect stats_list.bad_state to be yes
    expect stats_list.irqs to be 0
    expect stats_list.handled to be 0
end
test "ps2-keyboard-irq: queue event and typed caps overflow without unbounded growth"
    import SimPs2Keyboard
    set typed_full to "x"
    repeat 16 times
        set typed_full to typed_full + typed_full
    end
    expect length(typed_full) to be PS2_TYPED_CAP
    set full_queue to []
    repeat PS2_QUEUE_CAP times
        set full_queue to push(full_queue, "a")
    end
    set full_events to []
    repeat PS2_EVENT_CAP times
        set full_events to push(full_events, 0)
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to full_queue
    set kbd.events to full_events
    set kbd.typed to typed_full
    set full to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect full.ok to be yes
    expect full.text to be "a"
    expect full.keyboard.overflow to be 3
    expect length(full.keyboard.events) to be PS2_EVENT_CAP
    expect length(full.keyboard.queue) to be PS2_QUEUE_CAP
    expect length(full.keyboard.typed) to be PS2_TYPED_CAP
    set near_queue to []
    repeat PS2_QUEUE_CAP - 1 times
        set near_queue to push(near_queue, "a")
    end
    set near_events to []
    repeat PS2_EVENT_CAP - 1 times
        set near_events to push(near_events, 0)
    end
    set typed_near to text.slice(typed_full, 0, PS2_TYPED_CAP - 1)
    expect length(typed_near) to be PS2_TYPED_CAP - 1
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to near_queue
    set kbd2.events to near_events
    set kbd2.typed to typed_near
    set near to SimPs2Keyboard.keyboard_decode(kbd2, 28)
    expect near.ok to be yes
    expect near.keyboard.overflow to be 0
    expect length(near.keyboard.events) to be PS2_EVENT_CAP
    expect length(near.keyboard.queue) to be PS2_QUEUE_CAP
    expect length(near.keyboard.typed) to be PS2_TYPED_CAP
end
test "ps2-keyboard-irq: send_bytes enforces the per-call byte cap boundary"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disabled to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    set kbd.controller to disabled.controller
    set bytes to []
    repeat PS2_KBD_SEND_CAP + 1 times
        set bytes to push(bytes, 28)
    end
    set sent to SimPs2Keyboard.keyboard_send_bytes(kbd, bytes)
    expect sent.ok to be no
    expect sent.reason to be "dropped"
    expect length(sent.results) to be PS2_KBD_SEND_CAP
    expect length(sent.sent) to be 0
    expect sent.dropped to be PS2_KBD_SEND_CAP + 1
    expect sent.keyboard.dropped to be PS2_KBD_SEND_CAP + 1
end
test "ps2-keyboard-irq: long read_line drain leaves no residue and bounded cursor"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set line_queue to []
    repeat 2000 times
        set line_queue to push(line_queue, "a")
    end
    set line_queue to push(line_queue, "\n")
    set kbd.queue to line_queue
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect length(line.text) to be 2001
    expect line.keyboard.reads to be 2001
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
    expect SimPs2Keyboard.keyboard_read_line(line.keyboard).reason to be "empty"
    set many to SimPs2Keyboard.keyboard_new()
    set many.queue to ["a", "\n", "b", "\n"]
    set one to SimPs2Keyboard.keyboard_read_line(many)
    expect one.text to be "a\n"
    expect one.keyboard.queue_index to be 0
    expect length(one.keyboard.queue) to be 2
    expect one.keyboard.queue to be ["b", "\n"]
    set two to SimPs2Keyboard.keyboard_read_line(one.keyboard)
    expect two.text to be "b\n"
    expect length(two.keyboard.queue) to be 0
    expect two.keyboard.reads to be 4
end
test "ps2-keyboard-irq: failed write_kbd_out does not count an ack and decode drops count"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set occupied to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect occupied.ok to be yes
    set cmd to SimPs2Keyboard.controller_command(occupied.controller, PS2_CMD_WRITE_KBD_OUT)
    expect cmd.ok to be yes
    set write to SimPs2Keyboard.controller_write_data(cmd.controller, 65)
    expect write.ok to be no
    expect write.reason to be "overrun"
    expect write.controller.acks to be 0
    expect write.controller.dropped to be 1
    expect write.controller.pending to be ""
    expect write.controller.overrun to be yes
    set kbd to SimPs2Keyboard.keyboard_new()
    set bad to SimPs2Keyboard.keyboard_decode(kbd, -1)
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.keyboard.dropped to be 1
    set fractional to SimPs2Keyboard.keyboard_decode(bad.keyboard, 1.5)
    expect fractional.ok to be no
    expect fractional.keyboard.dropped to be 2
end
test "ps2-keyboard-irq: full read_char drain stays bounded and leaves no residue"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    repeat PS2_QUEUE_CAP times
        set q to push(q, "a")
    end
    set kbd.queue to q
    set got to 0
    set all_ok to yes
    set cur to kbd
    while got < PS2_QUEUE_CAP
        set r to SimPs2Keyboard.keyboard_read_char(cur)
        if r.ok is no or r.text is not "a" then
            set all_ok to no
        end
        set cur to r.keyboard
        expect cur.reads to be got + 1
        expect length(cur.queue) - cur.queue_index to be PS2_QUEUE_CAP - got - 1
        if got + 1 is PS2_QUEUE_CAP / 2 then
            expect length(cur.queue) to be PS2_QUEUE_CAP / 2
            expect cur.queue_index to be 0
        end
        set got to got + 1
    end
    expect got to be PS2_QUEUE_CAP
    expect all_ok to be yes
    expect cur.reads to be PS2_QUEUE_CAP
    expect length(cur.queue) to be 0
    expect cur.queue_index to be 0
    expect SimPs2Keyboard.keyboard_read_char(cur).reason to be "empty"
end
test "ps2-keyboard-irq: disabled keyboard rejects write_kbd_out and push injection"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disabled to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    set kbd.controller to disabled.controller
    set cmd to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_WRITE_KBD_OUT)
    expect cmd.ok to be yes
    set acks_before to cmd.controller.acks
    set write to SimPs2Keyboard.controller_write_data(cmd.controller, 28)
    expect write.ok to be no
    expect write.reason to be "keyboard_disabled"
    expect SimPs2Keyboard.controller_has_output(write.controller) to be no
    expect write.controller.acks to be acks_before
    expect write.controller.pending to be ""
    set kbd.controller to write.controller
    set irq to SimPs2Keyboard.keyboard_irq(kbd)
    expect irq.text to be ""
    expect irq.count to be 0
    expect irq.keyboard.queue to be []
    set push to SimPs2Keyboard.controller_try_push_output(write.controller, 28)
    expect push.ok to be no
    expect push.reason to be "keyboard_disabled"
    expect SimPs2Keyboard.controller_has_output(push.controller) to be no
    set enabled to SimPs2Keyboard.controller_command(push.controller, PS2_CMD_ENABLE_KBD)
    set allowed to SimPs2Keyboard.controller_try_push_output(enabled.controller, 28)
    expect allowed.ok to be yes
    expect allowed.value to be 28
end
test "ps2-keyboard-irq: fail-closed keyboard cannot be injected with output bytes"
    import SimPs2Keyboard
    set failed to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new_set(3))
    expect failed.init to be no
    expect failed.controller.keyboard_enabled to be no
    set cmd to SimPs2Keyboard.controller_command(failed.controller, PS2_CMD_WRITE_KBD_OUT)
    expect cmd.ok to be yes
    set write to SimPs2Keyboard.controller_write_data(cmd.controller, 28)
    expect write.ok to be no
    expect write.reason to be "keyboard_disabled"
    expect SimPs2Keyboard.controller_has_output(write.controller) to be no
    set failed.controller to write.controller
    set irq to SimPs2Keyboard.keyboard_irq(failed)
    expect irq.text to be ""
    expect irq.count to be 0
    expect irq.keyboard.queue to be []
    set push to SimPs2Keyboard.controller_try_push_output(failed.controller, 28)
    expect push.ok to be no
    expect push.reason to be "keyboard_disabled"
end
test "ps2-keyboard-irq: tampered queue_index is clamped by queue helpers"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b", "c"]
    set kbd.queue_index to -2
    expect SimPs2Keyboard.keyboard_stats(kbd).queued to be 3
    set c1 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect c1.ok to be yes
    expect c1.text to be "a"
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to ["a", "b"]
    set kbd2.queue_index to 99
    expect SimPs2Keyboard.keyboard_stats(kbd2).queued to be 0
    set e to SimPs2Keyboard.keyboard_read_char(kbd2)
    expect e.ok to be no
    expect e.reason to be "empty"
    set kbd3 to SimPs2Keyboard.keyboard_new()
    set kbd3.queue to ["a", "b"]
    set kbd3.queue_index to -1
    set l to SimPs2Keyboard.keyboard_read_line(kbd3)
    expect l.ok to be no
    expect l.reason to be "partial"
    expect length(l.keyboard.queue) to be 2
    expect l.keyboard.queue_index to be 0
    set kbd4 to SimPs2Keyboard.keyboard_new()
    set kbd4.queue to ["x"]
    set kbd4.queue_index to nothing
    expect SimPs2Keyboard.keyboard_stats(kbd4).queued to be 1
    set x to SimPs2Keyboard.keyboard_read_char(kbd4)
    expect x.ok to be yes
    expect x.text to be "x"
end
test "ps2-keyboard-irq: fractional and out-of-range cursors are normalized safely"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b", "c"]
    set kbd.queue_index to 1.5
    expect SimPs2Keyboard.keyboard_stats(kbd).queued to be 3
    set c1 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect c1.ok to be yes
    expect c1.text to be "a"
    expect c1.keyboard.queue_index to be 1
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to ["a", "\n", "b"]
    set kbd2.queue_index to 1.5
    set line to SimPs2Keyboard.keyboard_read_line(kbd2)
    expect line.ok to be yes
    expect line.text to be "a\n"
    expect line.keyboard.queue_index to be 0
    set ctrl to SimPs2Keyboard.controller_new()
    set recv to SimPs2Keyboard.controller_receive(ctrl, 28)
    set ctrl to recv.controller
    set ctrl.out_index to 0.5
    expect SimPs2Keyboard.controller_has_output(ctrl) to be yes
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 1
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be yes
    expect read.value to be 28
    set ctrl to read.controller
    expect SimPs2Keyboard.controller_has_output(ctrl) to be no
    set ctrl_neg to SimPs2Keyboard.controller_new()
    set recv_neg to SimPs2Keyboard.controller_receive(ctrl_neg, 28)
    set ctrl_neg to recv_neg.controller
    set ctrl_neg.out_index to -1
    expect SimPs2Keyboard.controller_has_output(ctrl_neg) to be yes
    expect SimPs2Keyboard.controller_pending_output(ctrl_neg) to be 1
    set read_neg to SimPs2Keyboard.controller_read_data(ctrl_neg)
    expect read_neg.ok to be yes
    expect read_neg.value to be 28
    set ctrl_big to SimPs2Keyboard.controller_new()
    set recv_big to SimPs2Keyboard.controller_receive(ctrl_big, 28)
    set ctrl_big to recv_big.controller
    set ctrl_big.out_index to 99
    expect SimPs2Keyboard.controller_has_output(ctrl_big) to be no
    expect SimPs2Keyboard.controller_pending_output(ctrl_big) to be 0
    set empty to SimPs2Keyboard.controller_read_data(ctrl_big)
    expect empty.ok to be no
    expect empty.reason to be "empty"
    set ctrl_nil to SimPs2Keyboard.controller_new()
    set recv_nil to SimPs2Keyboard.controller_receive(ctrl_nil, 28)
    set ctrl_nil to recv_nil.controller
    set ctrl_nil.out_index to nothing
    expect SimPs2Keyboard.controller_has_output(ctrl_nil) to be yes
    expect SimPs2Keyboard.controller_pending_output(ctrl_nil) to be 1
    set kbd3 to SimPs2Keyboard.keyboard_new()
    set kbd3.queue to ["x"]
    set kbd3.queue_index to 1.5
    set decoded to SimPs2Keyboard.keyboard_decode(kbd3, 28)
    expect decoded.keyboard.queue_index to be 0
    expect length(decoded.keyboard.queue) to be 2
end
test "ps2-keyboard-irq: fail-closed clears buffers even when invoked directly"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.queue to ["a"]
    set kbd.queue_index to 0
    set kbd.typed to "a"
    set kbd.inbox to [28]
    set kbd.events to [0]
    set recv to SimPs2Keyboard.controller_receive(kbd.controller, 28)
    set kbd.controller to recv.controller
    set failed to SimPs2Keyboard.keyboard_fail_closed(kbd, "forced")
    expect failed.init to be no
    expect failed.init_reason to be "forced"
    expect failed.queue to be []
    expect failed.queue_index to be 0
    expect failed.inbox to be []
    expect failed.typed to be ""
    expect failed.events to be []
    expect failed.controller.out to be []
    expect failed.controller.out_index to be 0
    expect failed.controller.self_test_ok to be no
    expect failed.self_test to be no
    expect failed.interface_ok to be no
    expect failed.dropped to be 2
end
test "ps2-keyboard-irq: interleaved decode and reads enforce the hard queue cap"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set peak to 0
    set i to 0
    while i < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        if length(kbd.queue) > peak then
            set peak to length(kbd.queue)
        end
        expect length(kbd.queue) to be i + 1
        expect kbd.queue_index to be 0
        set i to i + 1
    end
    expect peak to be PS2_QUEUE_CAP
    set j to 0
    while j < 128
        set got to SimPs2Keyboard.keyboard_read_char(kbd)
        expect got.ok to be yes
        expect got.text to be "a"
        set kbd to got.keyboard
        expect length(kbd.queue) to be PS2_QUEUE_CAP
        expect kbd.queue_index to be 1
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        if length(kbd.queue) > peak then
            set peak to length(kbd.queue)
        end
        expect length(kbd.queue) to be PS2_QUEUE_CAP
        expect kbd.queue_index to be 0
        set j to j + 1
    end
    expect peak to be PS2_QUEUE_CAP
    expect kbd.queue_index to be 0
    expect kbd.overflow to be 128
end
test "ps2-keyboard-irq: interleaved read_line consumption stays under the hard queue cap"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < 1024
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 90)
        set kbd to decoded.keyboard
        expect length(kbd.queue) to be 2
        set line to SimPs2Keyboard.keyboard_read_line(kbd)
        expect line.ok to be yes
        expect line.text to be "a\n"
        set kbd to line.keyboard
        expect length(kbd.queue) to be 0
        expect kbd.queue_index to be 0
        set i to i + 1
    end
    expect length(kbd.queue) to be 0
    expect kbd.overflow to be 0
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set j to 0
    while j < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd2, 28)
        set kbd2 to decoded.keyboard
        set j to j + 1
    end
    expect length(kbd2.queue) to be PS2_QUEUE_CAP
    expect kbd2.overflow to be 0
    set kbd2.events to []
    set overflow_before to kbd2.overflow
    set extra to SimPs2Keyboard.keyboard_decode(kbd2, 28)
    set kbd2 to extra.keyboard
    expect length(kbd2.queue) to be PS2_QUEUE_CAP
    expect kbd2.overflow to be overflow_before + 1
    set partial to SimPs2Keyboard.keyboard_read_line(kbd2)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    expect length(partial.keyboard.queue) to be PS2_QUEUE_CAP
    expect partial.keyboard.queue_index to be 0
end
test "ps2-keyboard-irq: controller_read_data fails closed on response flag desync"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set recv to SimPs2Keyboard.controller_receive(ctrl, 28)
    set ctrl to recv.controller
    set ctrl.response_flags to []
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be no
    expect read.reason to be "bad_controller_state"
    expect read.value to be 0
    expect read.response to be no
    expect read.controller.out_index to be 0
    expect read.controller.out to be []
    expect read.controller.response_flags to be []
    expect read.controller.overrun to be yes
    expect read.controller.dropped to be 1
    set ctrl2 to SimPs2Keyboard.controller_new()
    set recv2 to SimPs2Keyboard.controller_receive(ctrl2, 29)
    set ctrl2 to recv2.controller
    set ctrl2.response_flags to [yes]
    set flagged to SimPs2Keyboard.controller_read_data(ctrl2)
    expect flagged.ok to be yes
    expect flagged.value to be 29
    expect flagged.response to be yes
    set ctrl3 to SimPs2Keyboard.controller_new()
    set recv3 to SimPs2Keyboard.controller_receive(ctrl3, 30)
    set ctrl3 to recv3.controller
    set ctrl3.out to [28, 29]
    set ctrl3.response_flags to []
    set multi to SimPs2Keyboard.controller_read_data(ctrl3)
    expect multi.ok to be no
    expect multi.reason to be "bad_controller_state"
    expect multi.controller.out to be []
    expect multi.controller.response_flags to be []
    expect multi.controller.out_index to be 0
    expect multi.controller.dropped to be 2
    expect multi.controller.overrun to be yes
    set ctrl4 to SimPs2Keyboard.controller_new()
    set recv4 to SimPs2Keyboard.controller_receive(ctrl4, 31)
    set ctrl4 to recv4.controller
    set ctrl4.response_flags to nothing
    set nil_flags to SimPs2Keyboard.controller_read_data(ctrl4)
    expect nil_flags.ok to be no
    expect nil_flags.reason to be "bad_controller_state"
    expect nil_flags.controller.response_flags to be []
    expect nil_flags.controller.dropped to be 1
    set ctrl5 to SimPs2Keyboard.controller_new()
    set recv5 to SimPs2Keyboard.controller_receive(ctrl5, 32)
    set ctrl5 to recv5.controller
    set ctrl5.out_index to 99
    set stale to SimPs2Keyboard.controller_read_data(ctrl5)
    expect stale.ok to be no
    expect stale.reason to be "empty"
    expect stale.controller.out to be []
    expect stale.controller.out_index to be 0
    expect SimPs2Keyboard.controller_has_output(stale.controller) to be no
end
test "ps2-keyboard-irq: set 2 num lock selects keypad digits or navigation"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    expect kbd.num to be no
    set legacy to SimPs2Keyboard.keyboard_send_bytes(kbd, [105, 114, 122, 107, 115, 116, 108, 117, 125, 112])
    set legacy_ev to SimPs2Keyboard.keyboard_irq(legacy.keyboard)
    expect legacy_ev.text to be "1234567890"
    set on to SimPs2Keyboard.keyboard_send_bytes(legacy_ev.keyboard, [119])
    set on_ev to SimPs2Keyboard.keyboard_irq(on.keyboard)
    expect on_ev.keyboard.num to be yes
    set digits to SimPs2Keyboard.keyboard_send_bytes(on_ev.keyboard, [105, 114, 122, 107, 115, 116, 108, 117, 125, 112])
    set digit_ev to SimPs2Keyboard.keyboard_irq(digits.keyboard)
    expect digit_ev.text to be "1234567890"
    expect digit_ev.events[0].name to be "keypad_1"
    set off to SimPs2Keyboard.keyboard_send_bytes(digit_ev.keyboard, [240, 119, 119])
    set off_ev to SimPs2Keyboard.keyboard_irq(off.keyboard)
    expect off_ev.keyboard.num to be no
    set nav to SimPs2Keyboard.keyboard_send_bytes(off_ev.keyboard, [105, 107, 108, 112, 113, 114, 116, 117, 122, 125])
    set nav_ev to SimPs2Keyboard.keyboard_irq(nav.keyboard)
    expect nav_ev.text to be ""
    expect nav_ev.events[0].name to be "end"
    expect nav_ev.events[1].name to be "left"
    expect nav_ev.events[2].name to be "home"
    expect nav_ev.events[3].name to be "insert"
    expect nav_ev.events[4].name to be "delete"
    expect nav_ev.events[5].name to be "down"
    expect nav_ev.events[6].name to be "right"
    expect nav_ev.events[7].name to be "up"
    expect nav_ev.events[8].name to be "page_down"
    expect nav_ev.events[9].name to be "page_up"
    set center to SimPs2Keyboard.keyboard_send_bytes(nav_ev.keyboard, [115])
    set center_ev to SimPs2Keyboard.keyboard_irq(center.keyboard)
    expect center_ev.text to be ""
    expect center_ev.events[0].name to be "clear"
    expect center_ev.keyboard.unknown to be 0
end
test "ps2-keyboard-irq: keypad five center and num lock defaults agree across scancode sets"
    import SimPs2Keyboard
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set set1_seven to SimPs2Keyboard.keyboard_send_bytes(set1, [71])
    set set1_seven_ev to SimPs2Keyboard.keyboard_irq(set1_seven.keyboard)
    expect set1_seven_ev.text to be "7"
    expect set1_seven_ev.events[0].name to be "keypad_7"
    set set1_five to SimPs2Keyboard.keyboard_send_bytes(set1_seven_ev.keyboard, [76])
    set set1_five_ev to SimPs2Keyboard.keyboard_irq(set1_five.keyboard)
    expect set1_five_ev.text to be "5"
    expect set1_five_ev.events[0].name to be "keypad_5"
    set set1_off to SimPs2Keyboard.keyboard_send_bytes(set1_five_ev.keyboard, [69, 197, 69])
    set set1_off_ev to SimPs2Keyboard.keyboard_irq(set1_off.keyboard)
    expect set1_off_ev.keyboard.num to be no
    expect set1_off_ev.keyboard.num_explicit to be yes
    set set1_nav to SimPs2Keyboard.keyboard_send_bytes(set1_off_ev.keyboard, [71, 76])
    set set1_nav_ev to SimPs2Keyboard.keyboard_irq(set1_nav.keyboard)
    expect set1_nav_ev.text to be ""
    expect set1_nav_ev.events[0].name to be "home"
    expect set1_nav_ev.events[1].name to be "clear"
    expect set1_nav_ev.keyboard.unknown to be 0
    set set2 to SimPs2Keyboard.keyboard_new_set(2)
    set set2_seven to SimPs2Keyboard.keyboard_send_bytes(set2, [108])
    set set2_seven_ev to SimPs2Keyboard.keyboard_irq(set2_seven.keyboard)
    expect set2_seven_ev.text to be "7"
    expect set2_seven_ev.events[0].name to be "keypad_7"
    set set2_five to SimPs2Keyboard.keyboard_send_bytes(set2_seven_ev.keyboard, [115])
    set set2_five_ev to SimPs2Keyboard.keyboard_irq(set2_five.keyboard)
    expect set2_five_ev.text to be "5"
    expect set2_five_ev.events[0].name to be "keypad_5"
    set set2_off to SimPs2Keyboard.keyboard_send_bytes(set2_five_ev.keyboard, [119, 240, 119, 119])
    set set2_off_ev to SimPs2Keyboard.keyboard_irq(set2_off.keyboard)
    expect set2_off_ev.keyboard.num to be no
    expect set2_off_ev.keyboard.num_explicit to be yes
    set set2_nav to SimPs2Keyboard.keyboard_send_bytes(set2_off_ev.keyboard, [108, 115])
    set set2_nav_ev to SimPs2Keyboard.keyboard_irq(set2_nav.keyboard)
    expect set2_nav_ev.text to be ""
    expect set2_nav_ev.events[0].name to be "home"
    expect set2_nav_ev.events[1].name to be "clear"
    expect set2_nav_ev.keyboard.unknown to be 0
end
test "ps2-keyboard-irq: fail-closed resets parser and modifier latches"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.extended to yes
    set kbd.break_pending to yes
    set kbd.pause_remaining to 4
    set kbd.pause_expected to [1, 2]
    set kbd.shift to yes
    set kbd.ctrl to yes
    set kbd.alt to yes
    set kbd.left_shift to yes
    set kbd.right_shift to yes
    set kbd.left_ctrl to yes
    set kbd.right_ctrl to yes
    set kbd.left_alt to yes
    set kbd.right_alt to yes
    set kbd.caps to yes
    set kbd.num to yes
    set kbd.scroll to yes
    set kbd.leds to 7
    set failed to SimPs2Keyboard.keyboard_fail_closed(kbd, "forced")
    expect failed.extended to be no
    expect failed.break_pending to be no
    expect failed.pause_remaining to be 0
    expect failed.pause_expected to be []
    expect failed.shift to be no
    expect failed.ctrl to be no
    expect failed.alt to be no
    expect failed.left_shift to be no
    expect failed.right_shift to be no
    expect failed.left_ctrl to be no
    expect failed.right_ctrl to be no
    expect failed.left_alt to be no
    expect failed.right_alt to be no
    expect failed.caps to be no
    expect failed.num to be no
    expect failed.scroll to be no
    expect failed.leds to be 0
    expect failed.failed_closed to be yes
    set enable to SimPs2Keyboard.controller_command(failed.controller, PS2_CMD_ENABLE_KBD)
    set failed.controller to enable.controller
    set blocked to SimPs2Keyboard.keyboard_decode(failed, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "fail_closed"
    expect blocked.event to be nothing
    expect blocked.text to be ""
    expect blocked.keyboard.dropped to be failed.dropped + 1
    set blocked_send to SimPs2Keyboard.keyboard_send(failed, 28)
    expect blocked_send.ok to be no
    expect blocked_send.reason to be "fail_closed"
    set blocked_bytes to SimPs2Keyboard.keyboard_send_bytes(failed, [28])
    expect blocked_bytes.ok to be no
    expect blocked_bytes.reason to be "dropped"
    expect length(blocked_bytes.sent) to be 0
    expect blocked_bytes.dropped to be 1
    set recovered to SimPs2Keyboard.keyboard_init(failed)
    expect recovered.init to be yes
    expect recovered.failed_closed to be no
    set decoded to SimPs2Keyboard.keyboard_decode(recovered, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.keyboard.shift to be no
end
test "ps2-keyboard-irq: successful re-init clears stale modifier lock and LED state"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set dirty to SimPs2Keyboard.keyboard_send_bytes(kbd, [18, 88, 119, 126])
    set dirty_ev to SimPs2Keyboard.keyboard_irq(dirty.keyboard)
    expect dirty_ev.keyboard.shift to be yes
    expect dirty_ev.keyboard.caps to be yes
    expect dirty_ev.keyboard.num to be yes
    expect dirty_ev.keyboard.scroll to be yes
    expect dirty_ev.keyboard.leds to be KBD_LED_CAPS + KBD_LED_NUM + KBD_LED_SCROLL
    set reinit to SimPs2Keyboard.keyboard_init(dirty_ev.keyboard)
    expect reinit.init to be yes
    expect reinit.shift to be no
    expect reinit.ctrl to be no
    expect reinit.alt to be no
    expect reinit.left_shift to be no
    expect reinit.right_shift to be no
    expect reinit.left_ctrl to be no
    expect reinit.right_ctrl to be no
    expect reinit.left_alt to be no
    expect reinit.right_alt to be no
    expect reinit.caps to be no
    expect reinit.num to be no
    expect reinit.num_explicit to be no
    expect reinit.scroll to be no
    expect reinit.leds to be 0
    set after to SimPs2Keyboard.keyboard_send_bytes(reinit, [28])
    set after_ev to SimPs2Keyboard.keyboard_irq(after.keyboard)
    expect after_ev.text to be "a"
    expect after_ev.keyboard.shift to be no
end
test "ps2-keyboard-irq: desynced pause state resyncs without crashing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_remaining to 3
    set kbd.pause_expected to []
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.event.name to be "a"
    expect decoded.text to be "a"
    expect decoded.keyboard.pause_remaining to be 0
    expect decoded.keyboard.pause_expected to be []
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.pause_remaining to 2
    set kbd2.pause_expected to [1]
    set mismatch to SimPs2Keyboard.keyboard_decode(kbd2, 28)
    expect mismatch.ok to be yes
    expect mismatch.event.name to be "a"
    expect mismatch.keyboard.pause_remaining to be 0
    expect mismatch.keyboard.pause_expected to be []
end
test "ps2-keyboard-irq: bit helpers reject invalid indexes instead of spinning"
    import SimPs2Keyboard
    set base to 5
    expect SimPs2Keyboard.pk_set_bit(base, -1, 1) to be 5
    expect SimPs2Keyboard.pk_set_bit(base, 1.5, 1) to be 5
    expect SimPs2Keyboard.pk_set_bit(base, nothing, 1) to be 5
    expect SimPs2Keyboard.pk_set_bit(base, 64, 1) to be 5
    expect SimPs2Keyboard.pk_bit_value(base, -1) to be 0
    expect SimPs2Keyboard.pk_bit_value(base, 1.5) to be 0
    expect SimPs2Keyboard.pk_bit_value(base, nothing) to be 0
    expect SimPs2Keyboard.pk_bit_value(base, 64) to be 0
    expect SimPs2Keyboard.pk_set_bit(base, 1, 1) to be 7
    expect SimPs2Keyboard.pk_bit_value(base, 2) to be 1
end
test "ps2-keyboard-irq: clear and flush account for dropped inbox bytes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.inbox to [28, 29, 30]
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(kbd)
    expect cleared.inbox to be []
    expect cleared.dropped to be 3
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.inbox to [28, 29]
    set kbd2.dropped to 1
    set flushed to SimPs2Keyboard.keyboard_flush(kbd2)
    expect flushed.inbox to be []
    expect flushed.dropped to be 3
end
test "ps2-keyboard-irq: every single byte decodes without error on fresh and reused keyboards"
    import SimPs2Keyboard
    set i to 0
    while i < 256
        set kbd to SimPs2Keyboard.keyboard_new()
        set r to SimPs2Keyboard.keyboard_decode(kbd, i)
        expect r.ok to be yes
        expect is_text(r.reason) to be yes
        expect r.keyboard.kind to be "ps2-keyboard"
        expect length(r.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(r.keyboard.events) <= PS2_EVENT_CAP to be yes
        expect length(r.keyboard.inbox) <= PS2_KBD_INBOX_CAP to be yes
        expect r.keyboard.queue_index >= 0 to be yes
        expect r.keyboard.queue_index <= length(r.keyboard.queue) to be yes
        expect r.keyboard.dropped >= 0 to be yes
        expect r.keyboard.dropped <= PS2_MASK_CAP to be yes
        expect r.keyboard.overflow >= 0 to be yes
        expect r.keyboard.overflow <= PS2_MASK_CAP to be yes
        expect r.keyboard.bytes <= 1 to be yes
        expect length(r.events) <= 1 to be yes
        if r.event is nothing then
            expect length(r.events) to be 0
            expect r.text to be ""
        else
            expect length(r.events) to be 1
            expect r.events[0].name to be r.event.name
            expect r.events[0].code to be r.event.code
            expect r.events[0].scan_set to be 2
            expect r.event.pressed to be yes
            expect is_text(r.event.name) to be yes
        end
        set i to i + 1
    end
    set cur to SimPs2Keyboard.keyboard_new()
    set j to 0
    while j < 256
        set prev_dropped to cur.dropped
        set prev_overflow to cur.overflow
        set prev_bytes to cur.bytes
        set decoded to SimPs2Keyboard.keyboard_decode(cur, j)
        expect decoded.ok to be yes
        expect is_text(decoded.reason) to be yes
        expect length(decoded.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(decoded.keyboard.events) <= PS2_EVENT_CAP to be yes
        expect length(decoded.keyboard.inbox) <= PS2_KBD_INBOX_CAP to be yes
        expect decoded.keyboard.queue_index >= 0 to be yes
        expect decoded.keyboard.queue_index <= length(decoded.keyboard.queue) to be yes
        expect decoded.keyboard.dropped >= prev_dropped to be yes
        expect decoded.keyboard.dropped <= PS2_MASK_CAP to be yes
        expect decoded.keyboard.overflow >= prev_overflow to be yes
        expect decoded.keyboard.overflow <= PS2_MASK_CAP to be yes
        expect decoded.keyboard.bytes >= prev_bytes to be yes
        expect decoded.keyboard.bytes <= PS2_MASK_CAP to be yes
        expect length(decoded.events) <= 1 to be yes
        if decoded.event is nothing then
            expect length(decoded.events) to be 0
            expect decoded.text to be ""
        else
            expect length(decoded.events) to be 1
            expect decoded.events[0].name to be decoded.event.name
            expect decoded.events[0].code to be decoded.event.code
            expect decoded.events[0].scan_set to be 2
            expect is_text(decoded.event.name) to be yes
        end
        set cur to decoded.keyboard
        set j to j + 1
    end
    set rev to SimPs2Keyboard.keyboard_new()
    set k to 255
    while k >= 0
        set rdec to SimPs2Keyboard.keyboard_decode(rev, k)
        expect rdec.ok to be yes
        expect length(rdec.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(rdec.keyboard.events) <= PS2_EVENT_CAP to be yes
        expect rdec.keyboard.queue_index <= length(rdec.keyboard.queue) to be yes
        expect rdec.keyboard.dropped >= 0 to be yes
        expect rdec.keyboard.overflow >= 0 to be yes
        expect length(rdec.events) <= 1 to be yes
        if rdec.event is nothing then
            expect length(rdec.events) to be 0
        else
            expect rdec.events[0].name to be rdec.event.name
        end
        set rev to rdec.keyboard
        set k to k - 1
    end
end
test "ps2-keyboard-irq: controller reset accounts unread output and clears stale state"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [10, 20, 30]
    set ctrl.out_index to 1
    set ctrl.response_flags to [yes, no, yes]
    set ctrl.dropped to 2
    set ctrl.aux_enabled to yes
    set ctrl.irq_level to 1
    set ctrl.pending to ""
    set ctrl.inbuf to 0
    set ctrl.irq_enabled to yes
    set ctrl.config to 1
    set reset to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_RESET)
    expect reset.ok to be yes
    expect reset.reason to be "reset"
    expect reset.controller.dropped to be 4
    expect reset.controller.overrun to be yes
    expect reset.controller.aux_enabled to be no
    expect reset.controller.irq_level to be 0
    expect reset.controller.pending to be ""
    expect reset.controller.inbuf to be 0
    expect reset.controller.irq_enabled to be no
    expect reset.controller.config to be 0
    expect reset.controller.out to be [PS2_ACK]
    expect reset.controller.response_flags to be [yes]
    expect SimPs2Keyboard.controller_pending_output(reset.controller) to be 2
    set drained to SimPs2Keyboard.controller_new()
    set drained.out to [10, 20]
    set drained.out_index to 2
    set drained.response_flags to [yes, yes]
    set drained.dropped to 5
    set drained.aux_enabled to yes
    set drained.irq_level to 1
    set reset2 to SimPs2Keyboard.controller_command(drained, PS2_CMD_RESET)
    expect reset2.ok to be yes
    expect reset2.controller.dropped to be 5
    expect reset2.controller.overrun to be no
    expect reset2.controller.aux_enabled to be no
    expect reset2.controller.irq_level to be 0
    set malformed to SimPs2Keyboard.controller_new()
    set malformed.out to [10, 20]
    set malformed.out_index to 99
    set malformed.response_flags to [yes, yes]
    set reset3 to SimPs2Keyboard.controller_command(malformed, PS2_CMD_RESET)
    expect reset3.ok to be yes
    expect reset3.controller.dropped to be 2
    expect reset3.controller.overrun to be no
end
test "ps2-keyboard-irq: queue entry sanitizer drops non-text entries and counts drops"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to [42, "ok", nothing, [1]]
    set kbd.queue_index to 0
    set kbd.dropped to 0
    set cleaned to SimPs2Keyboard.pk_queue_sanitize_entry(kbd, 0)
    expect cleaned.queue to be ["ok", nothing, [1]]
    expect cleaned.dropped to be 1
    set cleaned2 to SimPs2Keyboard.pk_queue_sanitize_entry(cleaned, 1)
    expect cleaned2.queue to be ["ok", [1]]
    expect cleaned2.dropped to be 2
    set cleaned3 to SimPs2Keyboard.pk_queue_sanitize_entry(cleaned2, 1)
    expect cleaned3.queue to be ["ok"]
    expect cleaned3.dropped to be 3
    set untouched to SimPs2Keyboard.pk_queue_sanitize_entry(cleaned3, 99)
    expect untouched.queue to be ["ok"]
    expect untouched.dropped to be 3
    set unchanged to SimPs2Keyboard.pk_queue_sanitize_entry(SimPs2Keyboard.keyboard_new(), -1)
    expect unchanged.queue to be []
    expect unchanged.dropped to be 0
end
test "ps2-keyboard-irq: saturated queue preserves unread FIFO and drops newline"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.overflow to be 0
    expect kbd.dropped to be 0
    set kbd.events to []
    set overflow_before to kbd.overflow
    set dropped_before to kbd.dropped
    set newline to SimPs2Keyboard.keyboard_decode(kbd, 90)
    expect newline.ok to be yes
    expect newline.text to be "\n"
    set kbd to newline.keyboard
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.queue_index to be 0
    expect kbd.queue[0] to be "a"
    expect kbd.queue[length(kbd.queue) - 1] to be "a"
    expect kbd.overflow to be overflow_before + 1
    expect kbd.dropped to be dropped_before + 1
    expect kbd.overflow < PS2_MASK_CAP to be yes
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be no
    expect line.reason to be "partial"
    expect length(line.keyboard.queue) to be PS2_QUEUE_CAP
    expect line.keyboard.queue[0] to be "a"
    set consumed to SimPs2Keyboard.keyboard_read_char(line.keyboard)
    expect consumed.ok to be yes
    expect consumed.text to be "a"
    set admitted_nl to SimPs2Keyboard.keyboard_decode(consumed.keyboard, 90)
    expect admitted_nl.text to be "\n"
    expect length(admitted_nl.keyboard.queue) to be PS2_QUEUE_CAP
    expect admitted_nl.keyboard.queue_index to be 0
    expect admitted_nl.keyboard.queue[length(admitted_nl.keyboard.queue) - 1] to be "\n"
    set out to SimPs2Keyboard.keyboard_read_line(admitted_nl.keyboard)
    expect out.ok to be yes
    expect length(out.text) to be PS2_QUEUE_CAP
    expect text.slice(out.text, length(out.text) - 1, 1) to be "\n"
    expect length(out.keyboard.queue) to be 0
    expect out.keyboard.queue_index to be 0
    expect SimPs2Keyboard.keyboard_read_line(out.keyboard).reason to be "empty"
end
test "ps2-keyboard-irq: lines longer than the queue cap drop overflow until capacity frees"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    set kbd.events to []
    set i to 0
    while i < 256
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.overflow to be 256
    expect kbd.dropped to be 256
    set newline to SimPs2Keyboard.keyboard_decode(kbd, 90)
    set kbd to newline.keyboard
    expect newline.text to be "\n"
    expect kbd.overflow to be 257
    expect kbd.dropped to be 257
    expect kbd.queue[0] to be "a"
    expect kbd.queue[length(kbd.queue) - 1] to be "a"
    set partial to SimPs2Keyboard.keyboard_read_line(kbd)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    set first to SimPs2Keyboard.keyboard_read_char(partial.keyboard)
    expect first.ok to be yes
    set admitted_nl to SimPs2Keyboard.keyboard_decode(first.keyboard, 90)
    set kbd to admitted_nl.keyboard
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.queue[length(kbd.queue) - 1] to be "\n"
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect length(line.text) to be PS2_QUEUE_CAP
    expect text.slice(line.text, length(line.text) - 1, 1) to be "\n"
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
    expect line.keyboard.overflow >= 257 to be yes
    set drained to SimPs2Keyboard.keyboard_read_char(line.keyboard)
    expect drained.ok to be no
    expect drained.reason to be "empty"
end
test "ps2-keyboard-irq: mismatched pause candidates are replayed instead of swallowed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [20, 119, 225, 240, 20, 240, 119]
    set kbd.pause_remaining to 7
    set kbd.pause_buffer to []
    set first to SimPs2Keyboard.keyboard_decode(kbd, 20)
    expect first.reason to be "skipped"
    expect first.keyboard.pause_remaining to be 6
    expect first.keyboard.pause_buffer to be [20]
    set mismatch to SimPs2Keyboard.keyboard_decode(first.keyboard, 28)
    expect mismatch.ok to be yes
    expect mismatch.event.name to be "a"
    expect mismatch.text to be "a"
    expect length(mismatch.events) to be 1
    expect mismatch.events[0].name to be "a"
    expect mismatch.events[0].text to be "a"
    expect mismatch.keyboard.ctrl to be no
    expect mismatch.keyboard.left_ctrl to be no
    expect mismatch.keyboard.pause_remaining to be 0
    expect length(mismatch.keyboard.pause_expected) to be 0
    expect length(mismatch.keyboard.pause_buffer) to be 0
    expect mismatch.keyboard.queue to be ["a"]
    expect mismatch.keyboard.typed to be "a"
    expect mismatch.keyboard.makes to be 1
end
test "ps2-keyboard-irq: mismatched pause replay aggregates mixed text in decode API"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [20, 119, 225, 240, 20, 240, 119]
    set kbd.pause_remaining to 7
    set kbd.pause_buffer to []
    set first to SimPs2Keyboard.keyboard_decode(kbd, 41)
    expect first.ok to be yes
    expect first.text to be " "
    expect length(first.events) to be 1
    expect first.events[0].name to be "space"
    expect first.keyboard.pause_remaining to be 0
    expect length(first.keyboard.pause_expected) to be 0
    set mismatch to SimPs2Keyboard.keyboard_decode(first.keyboard, 90)
    expect mismatch.ok to be yes
    expect mismatch.text to be "\n"
    expect mismatch.event.name to be "enter"
    expect mismatch.keyboard.queue to be [" ", "\n"]
    expect mismatch.keyboard.typed to be " \n"
end
test "ps2-keyboard-irq: replayed pause bytes aggregate every event through keyboard_irq"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set queued to SimPs2Keyboard.keyboard_send_bytes(kbd, [225, 20, 28])
    expect queued.ok to be yes
    set serviced to SimPs2Keyboard.keyboard_irq(queued.keyboard)
    expect serviced.ok to be yes
    expect serviced.count to be 1
    expect serviced.text to be "a"
    expect length(serviced.events) to be 1
    expect serviced.events[0].name to be "a"
    expect serviced.events[0].pressed to be yes
    expect serviced.events[0].text to be "a"
    expect serviced.keyboard.ctrl to be no
    expect serviced.keyboard.left_ctrl to be no
    expect serviced.keyboard.queue to be ["a"]
    expect serviced.keyboard.typed to be "a"
    expect serviced.keyboard.makes to be 1
    set text_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set text_kbd.pause_expected to [119, 225, 240, 20, 240, 119]
    set text_kbd.pause_remaining to 6
    set text_kbd.pause_buffer to [20]
    set text_queued to SimPs2Keyboard.keyboard_send(text_kbd, 28)
    expect text_queued.ok to be yes
    set text_serviced to SimPs2Keyboard.keyboard_irq(text_queued.keyboard)
    expect text_serviced.count to be 1
    expect text_serviced.text to be "a"
    expect length(text_serviced.events) to be 1
    expect text_serviced.events[0].name to be "a"
    expect text_serviced.events[0].text to be "a"
    expect text_serviced.keyboard.ctrl to be no
    expect text_serviced.keyboard.left_ctrl to be no
    expect text_serviced.keyboard.queue to be ["a"]
    expect text_serviced.keyboard.typed to be "a"
end
test "ps2-keyboard-irq: break prefix followed by extended prefix cannot synthesize a make"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    set press to SimPs2Keyboard.keyboard_decode(ext.keyboard, 20)
    expect press.event.name to be "right_ctrl"
    expect press.event.pressed to be yes
    expect press.keyboard.right_ctrl to be yes
    set brk to SimPs2Keyboard.keyboard_decode(press.keyboard, PS2_PREFIX_BREAK_SET2)
    expect brk.keyboard.break_pending to be yes
    set reext to SimPs2Keyboard.keyboard_decode(brk.keyboard, PS2_PREFIX_EXTENDED)
    expect reext.keyboard.extended to be yes
    expect reext.keyboard.break_pending to be yes
    set release to SimPs2Keyboard.keyboard_decode(reext.keyboard, 20)
    expect release.event.name to be "right_ctrl"
    expect release.event.pressed to be no
    expect release.keyboard.right_ctrl to be no
    expect release.keyboard.ctrl to be no
end
test "ps2-keyboard-irq: corrupted containers fail closed instead of crashing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to nothing
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.keyboard.queue to be ["a"]
    set broken to SimPs2Keyboard.keyboard_new()
    set broken.queue to "not-a-list"
    set broken.queue_index to 0
    set line to SimPs2Keyboard.keyboard_read_line(broken)
    expect line.ok to be no
    expect line.reason to be "empty"
    expect line.keyboard.queue to be []
    set ch to SimPs2Keyboard.keyboard_read_char(broken)
    expect ch.ok to be no
    expect ch.reason to be "empty"
    expect ch.keyboard.queue to be []
    set inbox_kbd to SimPs2Keyboard.keyboard_new()
    set inbox_kbd.inbox to nothing
    expect SimPs2Keyboard.keyboard_pending(inbox_kbd) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(inbox_kbd) to be 0
    set irq to SimPs2Keyboard.keyboard_irq(inbox_kbd)
    expect irq.ok to be yes
    expect irq.count to be 0
    expect irq.keyboard.inbox to be []
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to nothing
    set ctrl.response_flags to nothing
    expect SimPs2Keyboard.controller_has_output(ctrl) to be no
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 0
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 0
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be no
    expect read.reason to be "empty"
    set push to SimPs2Keyboard.controller_try_push_output(ctrl, 28)
    expect push.ok to be yes
    expect push.value to be 28
    expect SimPs2Keyboard.controller_pending_output(push.controller) to be 1
    set stats_kbd to SimPs2Keyboard.keyboard_new()
    set stats_kbd.queue to nothing
    set stats_kbd.events to nothing
    set stats_kbd.inbox to nothing
    set stats to SimPs2Keyboard.keyboard_stats(stats_kbd)
    expect stats.queued to be 0
    expect stats.events to be 0
    expect stats.inbox to be 0
    expect stats.pending to be 0
    expect stats.typed to be ""
end
test "ps2-keyboard-irq: newline preserves a full queue with pending read_line cursor"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < 128
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be no
    expect line.reason to be "partial"
    expect line.keyboard.queue_index to be 0
    set kbd to line.keyboard
    set j to 128
    while j < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set j to j + 1
    end
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.queue_index to be 0
    set overflow_before to kbd.overflow
    set dropped_before to kbd.dropped
    set nl to SimPs2Keyboard.keyboard_decode(kbd, 90)
    set kbd to nl.keyboard
    expect nl.text to be "\n"
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect kbd.queue_index to be 0
    expect kbd.overflow to be overflow_before + 2
    expect kbd.dropped to be dropped_before + 1
    expect kbd.queue[length(kbd.queue) - 1] to be "a"
    set partial to SimPs2Keyboard.keyboard_read_line(kbd)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    set first to SimPs2Keyboard.keyboard_read_char(partial.keyboard)
    expect first.ok to be yes
    set nl2 to SimPs2Keyboard.keyboard_decode(first.keyboard, 90)
    set kbd to nl2.keyboard
    expect kbd.queue[length(kbd.queue) - 1] to be "\n"
    set out to SimPs2Keyboard.keyboard_read_line(kbd)
    expect out.ok to be yes
    expect length(out.text) to be PS2_QUEUE_CAP
    expect text.slice(out.text, length(out.text) - 1, 1) to be "\n"
    expect out.keyboard.queue_index to be 0
    expect length(out.keyboard.queue) to be 0
end
test "ps2-keyboard-irq: full queue drops non-newline and newline while preserving FIFO"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < PS2_QUEUE_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    set before to kbd.overflow
    set dropped_before to kbd.dropped
    set dropped to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect dropped.keyboard.overflow to be before + 2
    expect dropped.keyboard.dropped to be dropped_before + 1
    expect length(dropped.keyboard.queue) to be PS2_QUEUE_CAP
    expect dropped.keyboard.queue[0] to be "a"
    expect dropped.keyboard.queue[length(dropped.keyboard.queue) - 1] to be "a"
    set nl to SimPs2Keyboard.keyboard_decode(dropped.keyboard, 90)
    expect nl.text to be "\n"
    expect nl.keyboard.queue[0] to be "a"
    expect nl.keyboard.queue[length(nl.keyboard.queue) - 1] to be "a"
    expect nl.keyboard.overflow to be before + 4
    expect nl.keyboard.dropped to be dropped_before + 2
    expect length(nl.keyboard.queue) to be PS2_QUEUE_CAP
    set line to SimPs2Keyboard.keyboard_read_line(nl.keyboard)
    expect line.ok to be no
    expect line.reason to be "partial"
end
test "ps2-keyboard-irq: malformed break then extended then code is treated as break not make"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    set press to SimPs2Keyboard.keyboard_decode(ext.keyboard, 20)
    expect press.keyboard.right_ctrl to be yes
    set brk to SimPs2Keyboard.keyboard_decode(press.keyboard, PS2_PREFIX_BREAK_SET2)
    set reext to SimPs2Keyboard.keyboard_decode(brk.keyboard, PS2_PREFIX_EXTENDED)
    set rel to SimPs2Keyboard.keyboard_decode(reext.keyboard, 20)
    expect rel.event.pressed to be no
    expect rel.keyboard.right_ctrl to be no
end
test "ps2-keyboard-irq: corrupted typed and pause scalars normalize instead of crashing"
    import SimPs2Keyboard
    set nil_typed to SimPs2Keyboard.keyboard_new()
    set nil_typed.typed to nothing
    set a to SimPs2Keyboard.keyboard_decode(nil_typed, 28)
    expect a.ok to be yes
    expect a.text to be "a"
    expect a.keyboard.typed to be "a"
    set num_typed to SimPs2Keyboard.keyboard_new()
    set num_typed.typed to 12345
    set b to SimPs2Keyboard.keyboard_decode(num_typed, 28)
    expect b.ok to be yes
    expect b.text to be "a"
    expect b.keyboard.typed to be "a"
    expect b.keyboard.dropped to be 1
    expect b.keyboard.overflow to be 1
    set list_typed to SimPs2Keyboard.keyboard_new()
    set list_typed.typed to ["x"]
    set c to SimPs2Keyboard.keyboard_decode(list_typed, 28)
    expect c.ok to be yes
    expect c.text to be "a"
    expect c.keyboard.typed to be "a"
    expect c.keyboard.dropped to be 1
    expect c.keyboard.overflow to be 1
    set huge_typed to "x"
    repeat 17 times
        set huge_typed to huge_typed + huge_typed
    end
    expect length(huge_typed) to be PS2_TYPED_CAP * 2
    set huge_kbd to SimPs2Keyboard.keyboard_new()
    set huge_kbd.typed to huge_typed
    set d to SimPs2Keyboard.keyboard_decode(huge_kbd, 28)
    expect d.ok to be yes
    expect length(d.keyboard.typed) to be PS2_TYPED_CAP
    expect d.keyboard.dropped to be PS2_TYPED_CAP
    expect d.keyboard.overflow to be 1
    set stats_kbd to SimPs2Keyboard.keyboard_new()
    set stats_kbd.typed to 99
    expect SimPs2Keyboard.keyboard_stats(stats_kbd).typed to be ""
    set nil_pause to SimPs2Keyboard.keyboard_new()
    set nil_pause.pause_remaining to nothing
    set p1 to SimPs2Keyboard.keyboard_decode(nil_pause, 28)
    expect p1.ok to be yes
    expect p1.text to be "a"
    expect p1.keyboard.pause_remaining to be 0
    set text_pause to SimPs2Keyboard.keyboard_new()
    set text_pause.pause_remaining to "3"
    set p2 to SimPs2Keyboard.keyboard_decode(text_pause, 28)
    expect p2.ok to be yes
    expect p2.text to be "a"
    expect p2.keyboard.pause_remaining to be 0
    set neg_pause to SimPs2Keyboard.keyboard_new()
    set neg_pause.pause_remaining to -4
    set p3 to SimPs2Keyboard.keyboard_decode(neg_pause, 28)
    expect p3.ok to be yes
    expect p3.text to be "a"
    expect p3.keyboard.pause_remaining to be 0
    set frac_pause to SimPs2Keyboard.keyboard_new()
    set frac_pause.pause_remaining to 1.5
    set p4 to SimPs2Keyboard.keyboard_decode(frac_pause, 28)
    expect p4.ok to be yes
    expect p4.text to be "a"
    expect p4.keyboard.pause_remaining to be 0
    set huge_pause to SimPs2Keyboard.keyboard_new()
    set huge_pause.pause_remaining to 999
    set huge_pause.pause_expected to [1]
    set p5 to SimPs2Keyboard.keyboard_decode(huge_pause, 28)
    expect p5.ok to be yes
    expect p5.text to be "a"
    expect p5.keyboard.pause_remaining to be 0
    set nil_expected to SimPs2Keyboard.keyboard_new()
    set nil_expected.pause_remaining to 2
    set nil_expected.pause_expected to nothing
    set nil_expected.pause_buffer to nothing
    set p6 to SimPs2Keyboard.keyboard_decode(nil_expected, 28)
    expect p6.ok to be yes
    expect p6.text to be "a"
    expect p6.keyboard.pause_remaining to be 0
    expect p6.keyboard.pause_expected to be []
    expect p6.keyboard.pause_buffer to be []
end
test "ps2-keyboard-irq: non-text queue elements are sanitized and counted"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to [123, "a", {x: 1}, "\n"]
    set c0 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect c0.ok to be no
    expect c0.reason to be "bad_queue_entry"
    expect c0.text to be ""
    expect c0.keyboard.dropped to be 1
    set c1 to SimPs2Keyboard.keyboard_read_char(c0.keyboard)
    expect c1.ok to be yes
    expect c1.text to be "a"
    expect c1.keyboard.dropped to be 1
    set line to SimPs2Keyboard.keyboard_read_line(c1.keyboard)
    expect line.ok to be yes
    expect line.text to be "\n"
    expect line.keyboard.dropped to be 2
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
    set only_bad to SimPs2Keyboard.keyboard_new()
    set only_bad.queue to [nothing]
    set bad_char to SimPs2Keyboard.keyboard_read_char(only_bad)
    expect bad_char.ok to be no
    expect bad_char.reason to be "bad_queue_entry"
    expect bad_char.text to be ""
    expect bad_char.keyboard.dropped to be 1
    expect length(bad_char.keyboard.queue) to be 0
end
test "ps2-keyboard-irq: oversized corrupted pause buffers are discarded instead of replayed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_remaining to 2
    set kbd.pause_expected to [28, 90]
    set big to []
    repeat 64 times
        set big to push(big, 30)
    end
    set kbd.pause_buffer to big
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.event.name to be "a"
    expect decoded.text to be "a"
    expect decoded.keyboard.pause_remaining to be 0
    expect length(decoded.keyboard.pause_buffer) to be 0
    expect length(decoded.keyboard.pause_expected) to be 0
    expect decoded.keyboard.makes to be 1
    set expected_kbd to SimPs2Keyboard.keyboard_new()
    set expected_kbd.pause_remaining to 2
    set expected_kbd.pause_expected to big
    set expected_kbd.pause_buffer to []
    set trimmed to SimPs2Keyboard.keyboard_decode(expected_kbd, 28)
    expect trimmed.ok to be yes
    expect trimmed.event.name to be "a"
    expect trimmed.text to be "a"
    expect trimmed.keyboard.pause_remaining to be 0
    expect length(trimmed.keyboard.pause_expected) to be 0
end
test "ps2-keyboard-irq: corrupted pause byte containers are discarded before replay"
    import SimPs2Keyboard
    set bad_expected to SimPs2Keyboard.keyboard_new()
    set bad_expected.pause_remaining to 2
    set bad_expected.pause_expected to [28, {x: 1}]
    set bad_expected.pause_buffer to [28]
    set a to SimPs2Keyboard.keyboard_decode(bad_expected, 28)
    expect a.ok to be yes
    expect a.text to be "a"
    expect a.event.name to be "a"
    expect a.keyboard.pause_remaining to be 0
    expect a.keyboard.pause_expected to be []
    expect a.keyboard.pause_buffer to be []
    expect a.keyboard.makes to be 1
    set bad_buffer to SimPs2Keyboard.keyboard_new()
    set bad_buffer.pause_remaining to 2
    set bad_buffer.pause_expected to [28, 90]
    set bad_buffer.pause_buffer to [28, "x"]
    set b to SimPs2Keyboard.keyboard_decode(bad_buffer, 28)
    expect b.ok to be yes
    expect b.text to be "a"
    expect b.event.name to be "a"
    expect b.keyboard.pause_remaining to be 0
    expect length(b.keyboard.pause_expected) to be 0
    expect length(b.keyboard.pause_buffer) to be 0
    expect b.keyboard.makes to be 1
    set bad_remaining to SimPs2Keyboard.keyboard_new()
    set bad_remaining.pause_remaining to "9"
    set bad_remaining.pause_expected to nothing
    set bad_remaining.pause_buffer to nothing
    set c to SimPs2Keyboard.keyboard_decode(bad_remaining, PS2_PREFIX_PAUSE)
    expect c.reason to be "pause"
    expect c.keyboard.pause_remaining to be 7
    expect c.keyboard.pause_expected to be [20, 119, 225, 240, 20, 240, 119]
    expect c.keyboard.pause_buffer to be []
end
test "ps2-keyboard-irq: sustained input fills typed to the cap without unbounded state"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < PS2_EVENT_CAP
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    expect length(kbd.typed) to be PS2_EVENT_CAP
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect length(kbd.events) to be PS2_EVENT_CAP
    expect kbd.queue_index to be 0
    set seed to "a"
    repeat 16 times
        set seed to seed + seed
    end
    set seed to text.slice(seed, 0, PS2_TYPED_CAP - 64)
    set seed_len to length(seed)
    set kbd.typed to seed
    set kbd.typed_chars to seed_len
    set kbd.typed_bytes to seed_len
    set kbd.typed_ascii to yes
    set kbd.typed_verified to seed
    set kbd.typed_verified_bytes to seed_len
    set kbd.typed_verified_ascii to yes
    set i to 0
    while i < 64
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        set kbd to decoded.keyboard
        set i to i + 1
    end
    expect length(kbd.typed) to be PS2_TYPED_CAP
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect length(kbd.events) to be PS2_EVENT_CAP
    set overflow_before to kbd.overflow
    set i to 0
    while i < 64
        set extra to SimPs2Keyboard.keyboard_decode(kbd, 28)
        expect extra.ok to be yes
        expect length(extra.keyboard.typed) to be PS2_TYPED_CAP
        expect length(extra.keyboard.queue) to be PS2_QUEUE_CAP
        expect length(extra.keyboard.events) to be PS2_EVENT_CAP
        expect extra.keyboard.queue_index <= length(extra.keyboard.queue) to be yes
        set kbd to extra.keyboard
        set i to i + 1
    end
    expect kbd.overflow >= overflow_before + 64 to be yes
    expect length(kbd.typed) to be PS2_TYPED_CAP
    expect length(kbd.queue) to be PS2_QUEUE_CAP
    expect length(kbd.events) to be PS2_EVENT_CAP
end
test "ps2-keyboard-irq: re-enabling a self-test failed keyboard cannot bypass fail-closed decode"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set pre to SimPs2Keyboard.controller_receive(kbd.controller, 1)
    expect pre.ok to be yes
    set kbd.controller to pre.controller
    set failed to SimPs2Keyboard.keyboard_init(kbd)
    expect failed.init to be no
    expect failed.init_reason to be "self_test"
    expect failed.failed_closed to be yes
    expect failed.controller.keyboard_enabled to be no
    set enable to SimPs2Keyboard.controller_command(failed.controller, PS2_CMD_ENABLE_KBD)
    expect enable.controller.keyboard_enabled to be yes
    set failed.controller to enable.controller
    set blocked to SimPs2Keyboard.keyboard_decode(failed, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "fail_closed"
    expect blocked.event to be nothing
    expect blocked.text to be ""
    set blocked_send to SimPs2Keyboard.keyboard_send(failed, 28)
    expect blocked_send.ok to be no
    expect blocked_send.reason to be "fail_closed"
    set recovered to SimPs2Keyboard.keyboard_init(failed)
    expect recovered.init to be yes
    expect recovered.init_reason to be "ok"
    expect recovered.failed_closed to be no
    set decoded to SimPs2Keyboard.keyboard_decode(recovered, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
end
test "ps2-keyboard-irq: bit helpers reject malformed masks without crashing"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_set_bit(nothing, 1, 1) to be nothing
    expect SimPs2Keyboard.pk_set_bit("x", 1, 1) to be "x"
    expect SimPs2Keyboard.pk_set_bit(1.5, 1, 1) to be 1.5
    expect SimPs2Keyboard.pk_set_bit(-3, 1, 1) to be -3
    expect SimPs2Keyboard.pk_set_bit(5, 1, yes) to be 5
    expect SimPs2Keyboard.pk_set_bit(5, 1, 0) to be 5
    expect SimPs2Keyboard.pk_set_bit(7, 1, 0) to be 5
    expect SimPs2Keyboard.pk_bit_value(nothing, 1) to be 0
    expect SimPs2Keyboard.pk_bit_value("x", 1) to be 0
    expect SimPs2Keyboard.pk_bit_value(1.5, 1) to be 0
    expect SimPs2Keyboard.pk_bit_value(-3, 1) to be 0
    expect SimPs2Keyboard.pk_bit_value(7, 1) to be 1
end
test "ps2-keyboard-irq: corrupted name tables degrade to unknown instead of crashing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to nothing
    set kbd.set2_ext_names to 5
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.event.name to be "unknown"
    expect decoded.text to be ""
    expect decoded.keyboard.unknown to be 1
    set ext to SimPs2Keyboard.keyboard_decode(decoded.keyboard, PS2_PREFIX_EXTENDED)
    set ext_nav to SimPs2Keyboard.keyboard_decode(ext.keyboard, 105)
    expect ext_nav.ok to be yes
    expect ext_nav.event.name to be "unknown"
    expect ext_nav.keyboard.unknown to be 2
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    set set1.set1_names to "bad"
    set set1_decoded to SimPs2Keyboard.keyboard_decode(set1, 30)
    expect set1_decoded.ok to be yes
    expect set1_decoded.event.name to be "unknown"
    expect set1_decoded.text to be ""
    set keypad to SimPs2Keyboard.keyboard_new_set(1)
    set keypad.set1_keypad_names to nothing
    set keypad_decoded to SimPs2Keyboard.keyboard_decode(keypad, 71)
    expect keypad_decoded.ok to be yes
    expect keypad_decoded.event.name to be "home"
end
test "ps2-keyboard-irq: corrupted controller objects are normalized instead of crashing"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.controller to nothing
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.keyboard.controller.kind to be "i8042"
    set sent to SimPs2Keyboard.keyboard_send(decoded.keyboard, 29)
    expect sent.ok to be yes
    expect sent.keyboard.controller.kind to be "i8042"
    set stats to SimPs2Keyboard.keyboard_stats(sent.keyboard)
    expect stats.scancode_set to be 2
    expect stats.irq_line to be 0
    set irq to SimPs2Keyboard.keyboard_irq(sent.keyboard)
    expect irq.ok to be yes
    expect irq.keyboard.controller.kind to be "i8042"
    set flushed to SimPs2Keyboard.keyboard_flush(irq.keyboard)
    expect flushed.controller.kind to be "i8042"
    expect SimPs2Keyboard.keyboard_pending(flushed) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(flushed) to be 0
    set bad to SimPs2Keyboard.keyboard_new()
    set bad.controller to "bogus"
    set recovered to SimPs2Keyboard.keyboard_init(bad)
    expect recovered.init to be no
    expect recovered.init_reason to be "bad_controller_state"
    expect recovered.failed_closed to be yes
    expect recovered.bad_state to be yes
    expect recovered.controller.kind to be "i8042"
    expect recovered.controller.bad_state to be yes
end
test "ps2-keyboard-irq: incomplete controller maps are normalized fail-closed before send accounting"
    import SimPs2Keyboard
    set empty to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set empty.controller to {}
    set empty_sent to SimPs2Keyboard.keyboard_send(empty, 29)
    expect empty_sent.ok to be no
    expect empty_sent.reason to be "bad_controller_state"
    expect empty_sent.keyboard.controller.kind to be "i8042"
    expect empty_sent.keyboard.controller.irq_enabled to be no
    expect empty_sent.keyboard.controller.irqs to be 0
    expect empty_sent.keyboard.controller.bad_state to be yes
    expect empty_sent.keyboard.bad_state to be yes
    expect empty_sent.keyboard.dropped to be 1
    expect SimPs2Keyboard.keyboard_pending(empty_sent.keyboard) to be 0
    set live to SimPs2Keyboard.keyboard_new()
    set live.controller to {}
    set live to SimPs2Keyboard.keyboard_init(live)
    expect live.init to be no
    expect live.init_reason to be "bad_controller_state"
    expect live.failed_closed to be yes
    expect live.bad_state to be yes
    expect live.controller.bad_state to be yes
    set partial to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set partial.controller to {kind: "i8042"}
    set partial_sent to SimPs2Keyboard.keyboard_send(partial, 30)
    expect partial_sent.ok to be no
    expect partial_sent.reason to be "keyboard_disabled"
    expect partial_sent.keyboard.controller.keyboard_enabled to be no
    expect partial_sent.keyboard.controller.irq_enabled to be no
    expect partial_sent.keyboard.controller.dropped to be 1
    expect length(partial_sent.keyboard.controller.out) to be 0
    set partial_recovered to SimPs2Keyboard.keyboard_init(partial_sent.keyboard)
    expect partial_recovered.init to be no
    expect partial_recovered.init_reason to be "bad_controller_state"
    expect partial_recovered.bad_state to be yes
    expect partial_recovered.controller.bad_state to be yes
    set partial_ok to SimPs2Keyboard.keyboard_send(partial_recovered, 30)
    expect partial_ok.ok to be no
    expect partial_ok.keyboard.bad_state to be yes
    expect partial_ok.keyboard.controller.bad_state to be yes
    expect partial_ok.keyboard.controller.out_index to be 0
    expect length(partial_ok.keyboard.controller.out) to be 0
    set wrong to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set wrong.controller to {kind: "ps2-keyboard", irqs: 0, config: 0, out: [], response_flags: []}
    set wrong_sent to SimPs2Keyboard.keyboard_send(wrong, 31)
    expect wrong_sent.ok to be no
    expect wrong_sent.reason to be "bad_controller_state"
    expect wrong_sent.keyboard.controller.kind to be "i8042"
    expect wrong_sent.keyboard.controller.irqs to be 0
    expect wrong_sent.keyboard.controller.bad_state to be yes
end
test "ps2-keyboard-irq: partial initialized controller schema cannot fail open or crash counters"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.controller to {kind: "i8042", irqs: 0, config: 0, out: [], response_flags: []}
    set sent to SimPs2Keyboard.keyboard_send(kbd, 28)
    expect sent.ok to be no
    expect sent.reason to be "keyboard_disabled"
    expect sent.keyboard.controller.keyboard_enabled to be no
    expect sent.keyboard.controller.irq_enabled to be no
    expect sent.keyboard.controller.reads to be 0
    expect sent.keyboard.controller.dropped to be 1
    expect sent.keyboard.controller.commands to be 0
    set drain to SimPs2Keyboard.keyboard_irq(sent.keyboard)
    expect drain.ok to be no
    expect drain.reason to be "bad_controller_state"
    expect drain.keyboard.controller.reads to be 0
    expect drain.keyboard.controller.dropped >= 1 to be yes
    expect drain.keyboard.dropped >= 1 to be yes
    set partial to SimPs2Keyboard.keyboard_new()
    set partial.controller to {kind: "i8042", keyboard_enabled: yes, irq_enabled: yes}
    set partial_sent to SimPs2Keyboard.keyboard_send(partial, 29)
    expect partial_sent.ok to be no
    expect partial_sent.reason to be "bad_controller_state"
    expect partial_sent.keyboard.bad_state to be yes
    expect partial_sent.keyboard.controller.bad_state to be yes
    expect partial_sent.keyboard.controller.dropped to be 1
    expect partial_sent.keyboard.controller.reads to be 0
    expect partial_sent.keyboard.controller.acks to be 0
    set drained to SimPs2Keyboard.keyboard_irq(partial_sent.keyboard)
    expect drained.ok to be no
    expect drained.reason to be "bad_controller_state"
    expect drained.count to be 0
    expect drained.keyboard.controller.reads to be 0
    expect drained.keyboard.controller.acks to be 0
end
test "ps2-keyboard-irq: self-test attestation only latches after the response is accepted"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set occupied to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect occupied.ok to be yes
    set selftest to SimPs2Keyboard.controller_command(occupied.controller, PS2_CMD_SELF_TEST)
    expect selftest.ok to be no
    expect selftest.reason to be "overrun"
    expect selftest.controller.self_test_ok to be no
    expect SimPs2Keyboard.controller_status(selftest.controller) to be PS2_STATUS_OBF + PS2_STATUS_OVERRUN
    set drained to SimPs2Keyboard.controller_read_data(selftest.controller)
    expect drained.ok to be yes
    expect drained.value to be 28
    expect drained.controller.overrun to be no
    set retry to SimPs2Keyboard.controller_command(drained.controller, PS2_CMD_SELF_TEST)
    expect retry.ok to be yes
    expect retry.reason to be "self_test"
    expect retry.controller.self_test_ok to be yes
    expect SimPs2Keyboard.controller_status(retry.controller) to be 13
end
test "ps2-keyboard-irq: corrupted keyboard counters normalize before any mutation"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.dropped to nothing
    set kbd.unknown to "bad"
    set kbd.makes to 1.5
    set kbd.breaks to -7
    set kbd.bytes to "9"
    set kbd.overflow to nothing
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.keyboard.dropped to be 0
    expect decoded.keyboard.unknown to be 0
    expect decoded.keyboard.makes to be 1
    expect decoded.keyboard.breaks to be 0
    expect decoded.keyboard.bytes to be 1
    expect decoded.keyboard.overflow to be 0
    set stats_kbd to SimPs2Keyboard.keyboard_new()
    set stats_kbd.handled to nothing
    set stats_kbd.reads to "x"
    set stats_kbd.irqs to -3
    set stats_kbd.led_writes to 2.5
    set stats to SimPs2Keyboard.keyboard_stats(stats_kbd)
    expect stats.handled to be 0
    expect stats.reads to be 0
    expect stats.irqs to be 0
    expect stats.led_writes to be 0
    set send_kbd to SimPs2Keyboard.keyboard_new()
    set send_kbd.dropped to "bad"
    set bad_send to SimPs2Keyboard.keyboard_send_bytes(send_kbd, nothing)
    expect bad_send.ok to be no
    expect bad_send.dropped to be 1
    expect bad_send.keyboard.dropped to be 1
    set clear_kbd to SimPs2Keyboard.keyboard_new()
    set clear_kbd.dropped to nothing
    set clear_kbd.inbox to [28, 29]
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(clear_kbd)
    expect cleared.dropped to be 2
    set flush_kbd to SimPs2Keyboard.keyboard_new()
    set flush_kbd.dropped to 1.5
    set flush_kbd.inbox to [28]
    set flushed to SimPs2Keyboard.keyboard_flush(flush_kbd)
    expect flushed.dropped to be 1
    set fail_kbd to SimPs2Keyboard.keyboard_new()
    set fail_kbd.dropped to -3
    set fail_kbd.inbox to [28]
    set failed to SimPs2Keyboard.keyboard_fail_closed(fail_kbd, "forced")
    expect failed.dropped to be 1
end
test "ps2-keyboard-irq: tampered over-cap queue and inbox are clamped with drop accounting"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    repeat PS2_QUEUE_CAP + 5 times
        set q to push(q, "a")
    end
    set kbd.queue to q
    set ch to SimPs2Keyboard.keyboard_read_char(kbd)
    expect ch.ok to be yes
    expect ch.text to be "a"
    expect length(ch.keyboard.queue) <= PS2_QUEUE_CAP to be yes
    expect ch.keyboard.dropped to be 5
    set line_kbd to SimPs2Keyboard.keyboard_new()
    set lq to []
    repeat PS2_QUEUE_CAP + 3 times
        set lq to push(lq, "a")
    end
    set lq to push(lq, "\n")
    set line_kbd.queue to lq
    set line to SimPs2Keyboard.keyboard_read_line(line_kbd)
    expect line.ok to be yes
    expect line.reason to be "ok"
    expect length(line.text) to be PS2_QUEUE_CAP
    expect text.slice(line.text, length(line.text) - 1, 1) to be "\n"
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
    expect line.keyboard.dropped to be 4
    set inbox_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set big_inbox to []
    repeat PS2_KBD_INBOX_CAP + 3 times
        set big_inbox to push(big_inbox, 28)
    end
    set inbox_kbd.inbox to big_inbox
    set drained to SimPs2Keyboard.keyboard_irq(inbox_kbd)
    expect drained.ok to be yes
    expect drained.count to be PS2_KBD_INBOX_CAP
    expect length(drained.keyboard.inbox) to be 0
    expect drained.keyboard.dropped to be 3
end
test "ps2-keyboard-irq: oversized queue entries are clamped before reads"
    import SimPs2Keyboard
    set long_entry to ""
    repeat PS2_QUEUE_ENTRY_CAP * 8 times
        set long_entry to long_entry + "x"
    end
    expect length(long_entry) to be PS2_QUEUE_ENTRY_CAP * 8
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to [long_entry, "\n"]
    set ch to SimPs2Keyboard.keyboard_read_char(kbd)
    expect ch.ok to be yes
    expect ch.text to be "x"
    expect ch.keyboard.dropped to be PS2_QUEUE_ENTRY_CAP * 7
    expect ch.keyboard.queue_index to be 0
    expect length(ch.keyboard.queue[0]) to be PS2_QUEUE_ENTRY_CAP - 1
    set line_kbd to SimPs2Keyboard.keyboard_new()
    set line_kbd.queue to [long_entry, "\n"]
    set line to SimPs2Keyboard.keyboard_read_line(line_kbd)
    expect line.ok to be yes
    expect line.text to be text.slice(long_entry, 0, PS2_QUEUE_ENTRY_CAP) + "\n"
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.dropped to be PS2_QUEUE_ENTRY_CAP * 7
    set admitted to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), long_entry)
    expect admitted.ok to be yes
    expect length(admitted.keyboard.queue[0]) to be PS2_QUEUE_ENTRY_CAP
end
test "ps2-keyboard-irq: unknown controller pending state is cleared instead of wedging"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.pending to "bogus_pending_state"
    set read to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_READ_CONFIG)
    expect read.ok to be yes
    expect read.reason to be "read_config"
    expect read.controller.pending to be ""
    expect read.controller.dropped to be 1
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd_ctrl to kbd.controller
    set kbd_ctrl.pending to "not_a_real_state"
    set kbd.controller to kbd_ctrl
    set synced to SimPs2Keyboard.keyboard_sync_leds(kbd)
    expect synced.controller.pending to be ""
    expect synced.controller.dropped to be 1
end
test "ps2-keyboard-irq: malformed keyboard objects fail closed instead of fabricating a driver"
    import SimPs2Keyboard
    set nothing_decode to SimPs2Keyboard.keyboard_decode(nothing, 28)
    expect nothing_decode.ok to be no
    expect nothing_decode.reason to be "bad_state"
    expect nothing_decode.text to be ""
    expect nothing_decode.keyboard.kind to be "ps2-keyboard"
    expect nothing_decode.keyboard.bad_state to be yes
    expect nothing_decode.keyboard.dropped to be 1
    set empty_decode to SimPs2Keyboard.keyboard_decode({}, 28)
    expect empty_decode.ok to be no
    expect empty_decode.reason to be "bad_state"
    expect empty_decode.keyboard.bad_state to be yes
    set text_decode to SimPs2Keyboard.keyboard_decode("bad", 28)
    expect text_decode.ok to be no
    expect text_decode.reason to be "bad_state"
    expect text_decode.text to be ""
    set number_decode to SimPs2Keyboard.keyboard_decode(42, 28)
    expect number_decode.ok to be no
    expect number_decode.reason to be "bad_state"
    set list_decode to SimPs2Keyboard.keyboard_decode(["x"], 28)
    expect list_decode.ok to be no
    expect list_decode.reason to be "bad_state"
    set bool_decode to SimPs2Keyboard.keyboard_decode(yes, 28)
    expect bool_decode.ok to be no
    expect bool_decode.reason to be "bad_state"
    set sent to SimPs2Keyboard.keyboard_send(nothing, 28)
    expect sent.ok to be no
    expect sent.reason to be "bad_state"
    expect sent.keyboard.kind to be "ps2-keyboard"
    expect sent.keyboard.bad_state to be yes
    expect SimPs2Keyboard.keyboard_pending(sent.keyboard) to be 0
    set stats to SimPs2Keyboard.keyboard_stats(42)
    expect stats.scancode_set to be 2
    expect stats.queued to be 0
    set irq to SimPs2Keyboard.keyboard_irq("bad")
    expect irq.ok to be no
    expect irq.reason to be "bad_state"
    expect irq.count to be 0
    expect irq.keyboard.kind to be "ps2-keyboard"
    expect irq.keyboard.bad_state to be yes
    set ch to SimPs2Keyboard.keyboard_read_char(yes)
    expect ch.ok to be no
    expect ch.reason to be "bad_state"
    expect ch.keyboard.kind to be "ps2-keyboard"
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(["x"])
    expect cleared.kind to be "ps2-keyboard"
    set mods to SimPs2Keyboard.keyboard_modifiers(nothing)
    expect mods.shift to be no
end
test "ps2-keyboard-irq: tampered scancode set is rejected fail-closed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.scancode_set to 3
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 30)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_scancode_set"
    expect decoded.event to be nothing
    expect decoded.text to be ""
    expect decoded.keyboard.scancode_set to be 2
    expect decoded.keyboard.set_error to be yes
    set failed to SimPs2Keyboard.keyboard_init(decoded.keyboard)
    expect failed.init to be no
    expect failed.init_reason to be "bad_scancode_set"
    expect failed.controller.keyboard_enabled to be no
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.scancode_set to be 2
    expect stats.set_error to be yes
end
test "ps2-keyboard-irq: corrupted keyboard flags and init reason normalize before use"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.extended to "yes"
    set kbd.break_pending to 1
    set kbd.set_error to 0
    set kbd.failed_closed to "no"
    set kbd.shift to 7
    set kbd.ctrl to nothing
    set kbd.alt to ["x"]
    set kbd.caps to -1
    set kbd.num to "no"
    set kbd.num_explicit to 2
    set kbd.scroll to yes
    set kbd.init to "yes"
    set kbd.self_test to 1
    set kbd.interface_ok to nothing
    set kbd.led_pending to "yes"
    set kbd.init_reason to 42
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_scancode_set"
    expect decoded.event to be nothing
    expect decoded.text to be ""
    expect decoded.keyboard.extended to be no
    expect decoded.keyboard.break_pending to be no
    expect decoded.keyboard.set_error to be yes
    expect decoded.keyboard.failed_closed to be yes
    expect decoded.keyboard.shift to be no
    expect decoded.keyboard.ctrl to be no
    expect decoded.keyboard.alt to be no
    expect decoded.keyboard.caps to be no
    expect decoded.keyboard.num to be no
    expect decoded.keyboard.num_explicit to be no
    expect decoded.keyboard.scroll to be yes
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.set_error to be yes
    expect stats.failed_closed to be yes
    expect stats.init_reason to be ""
    expect stats.self_test to be no
    expect stats.interface_ok to be no
    expect stats.led_pending to be no
    expect stats.init to be no
end
test "ps2-keyboard-irq: lower-level helpers harden direct malformed calls"
    import SimPs2Keyboard
    expect SimPs2Keyboard.controller_has_output(nothing) to be no
    expect SimPs2Keyboard.controller_pending_output(nothing) to be 0
    expect SimPs2Keyboard.controller_irq_line(nothing) to be 0
    set noted to SimPs2Keyboard.controller_note_irq(nothing)
    expect noted.kind to be "i8042"
    expect noted.irqs to be 0
    expect noted.irq_level to be 0
    expect SimPs2Keyboard.keyboard_name(nothing, 28, no) to be "a"
    expect SimPs2Keyboard.keyboard_name({}, 28, no) to be "a"
    expect SimPs2Keyboard.keyboard_name("bad", 28, no) to be "a"
    set named to SimPs2Keyboard.keyboard_new()
    expect SimPs2Keyboard.keyboard_name(named, 1.5, no) to be ""
    expect SimPs2Keyboard.keyboard_name(named, -1, no) to be ""
    expect SimPs2Keyboard.keyboard_name(named, 128, no) to be ""
    expect SimPs2Keyboard.pk_name_at(named.set2_names, 1.5) to be ""
end
test "ps2-keyboard-irq: replayed pause text aggregates across every replayed byte"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [119, 225, 240, 20, 240, 119]
    set kbd.pause_remaining to 6
    set kbd.pause_buffer to [20]
    set mismatch to SimPs2Keyboard.keyboard_decode(kbd, 90)
    expect mismatch.ok to be yes
    expect mismatch.text to be "\n"
    expect length(mismatch.events) to be 1
    expect mismatch.events[0].name to be "enter"
    expect mismatch.events[0].text to be "\n"
    expect mismatch.event.name to be "enter"
    expect mismatch.keyboard.typed to be "\n"
    expect mismatch.keyboard.queue to be ["\n"]
    expect mismatch.keyboard.pause_remaining to be 0
    expect length(mismatch.keyboard.pause_expected) to be 0
end
test "ps2-keyboard-irq: over-cap event logs are trimmed with overflow accounting"
    import SimPs2Keyboard
    set full_events to []
    repeat PS2_EVENT_CAP + 5 times
        set full_events to push(full_events, 0)
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.events to full_events
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.events to be PS2_EVENT_CAP
    expect stats.overflow to be 5
    set cleaned to SimPs2Keyboard.keyboard_modifiers(kbd)
    expect cleaned.caps to be no
end
test "ps2-keyboard-irq: corrupted response flags fail closed before IRQ classification"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 29, 30]
    set ctrl.response_flags to [1, "yes", no]
    set first to SimPs2Keyboard.controller_read_data(ctrl)
    expect first.ok to be no
    expect first.reason to be "bad_controller_state"
    expect length(first.controller.out) to be 0
    expect length(first.controller.response_flags) to be 0
    expect first.controller.bad_state to be yes
    expect first.controller.dropped > 0 to be yes
    set flagged_ctrl to SimPs2Keyboard.controller_new()
    set flagged_ctrl.out to [30]
    set flagged_ctrl.response_flags to ["yes"]
    set flagged to SimPs2Keyboard.controller_read_data(flagged_ctrl)
    expect flagged.ok to be no
    expect flagged.reason to be "bad_controller_state"
    expect flagged.controller.bad_state to be yes
    set data_ctrl to SimPs2Keyboard.controller_new()
    set data_ctrl.out to [28]
    set data_ctrl.response_flags to [0]
    set data to SimPs2Keyboard.controller_read_data(data_ctrl)
    expect data.ok to be no
    expect data.reason to be "bad_controller_state"
    expect data.controller.bad_state to be yes
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd_ctrl to kbd.controller
    set kbd_ctrl.out to [28]
    set kbd_ctrl.response_flags to [1]
    set kbd.controller to kbd_ctrl
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.count to be 0
    expect serviced.text to be ""
    expect serviced.keyboard.typed to be ""
    expect serviced.keyboard.bytes to be 0
end
test "ps2-keyboard-irq: stale BAT pending with empty output is emitted and cleared"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.irq_enabled to yes
    set ctrl.bat_pending to yes
    set ctrl.out to []
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 1
    expect SimPs2Keyboard.controller_has_output(ctrl) to be yes
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 1
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be yes
    expect read.value to be PS2_BAT
    expect read.response to be yes
    expect read.reason to be "bat"
    expect read.controller.bat_pending to be no
    expect SimPs2Keyboard.controller_pending_output(read.controller) to be 0
    expect SimPs2Keyboard.controller_has_output(read.controller) to be no
    set kbd to SimPs2Keyboard.keyboard_new()
    set bat_ctrl to kbd.controller
    set bat_ctrl.irq_enabled to yes
    set bat_ctrl.bat_pending to yes
    set bat_ctrl.out to []
    set kbd.controller to bat_ctrl
    expect SimPs2Keyboard.keyboard_pending(kbd) to be 1
    expect SimPs2Keyboard.keyboard_has_irq(kbd) to be 1
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.count to be 0
    expect serviced.keyboard.controller.bat_pending to be no
    expect SimPs2Keyboard.keyboard_pending(serviced.keyboard) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(serviced.keyboard) to be 0
end
test "ps2-keyboard-irq: expanding uppercase text cannot exceed the typed cap"
    import SimPs2Keyboard
    set typed_full to "x"
    repeat 16 times
        set typed_full to typed_full + typed_full
    end
    expect length(typed_full) to be PS2_TYPED_CAP
    set typed_near to text.slice(typed_full, 0, PS2_TYPED_CAP - 1)
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to typed_near
    set kbd.typed_chars to length(typed_near)
    set kbd.typed_bytes to length(bytes_from_text(typed_near))
    set kbd.typed_ascii to yes
    set kbd.typed_verified to typed_near
    set kbd.typed_verified_bytes to length(bytes_from_text(typed_near))
    set kbd.typed_verified_ascii to yes
    set appended to SimPs2Keyboard.pk_typed_append(kbd, "SS")
    expect appended.typed is typed_near + "S" to be yes
    expect length(appended.typed) to be PS2_TYPED_CAP
    expect appended.typed_chars to be PS2_TYPED_CAP
    expect appended.typed_bytes to be PS2_TYPED_CAP
    expect appended.overflow to be 1
    expect appended.typed_verified to be appended.typed
    set poison to SimPs2Keyboard.keyboard_new()
    set poison.set2_names to SimPs2Keyboard.pk_list_set(poison.set2_names, 28, "ß")
    set poison_decoded to SimPs2Keyboard.keyboard_decode(poison, 28)
    expect poison_decoded.ok to be yes
    expect poison_decoded.text to be ""
    expect poison_decoded.keyboard.typed to be ""
end
test "ps2-keyboard-irq: commands are rejected while a data sequence is pending"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set pending to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    expect pending.ok to be yes
    expect pending.controller.pending to be "write_config"
    set blocked to SimPs2Keyboard.controller_command(pending.controller, PS2_CMD_READ_CONFIG)
    expect blocked.ok to be no
    expect blocked.reason to be "command_pending"
    expect blocked.controller.pending to be "write_config"
    expect blocked.controller.dropped to be 1
    expect SimPs2Keyboard.controller_pending_output(blocked.controller) to be 0
    set written to SimPs2Keyboard.controller_write_data(blocked.controller, 1)
    expect written.ok to be yes
    expect written.reason to be "write_config"
    expect written.controller.pending to be ""
    expect written.controller.config to be 1
end
test "ps2-keyboard-irq: write_aux_out data is rejected while aux is disabled"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_AUX_OUT)
    expect cmd.ok to be yes
    expect cmd.controller.pending to be "write_aux_out"
    set rejected to SimPs2Keyboard.controller_write_data(cmd.controller, 1)
    expect rejected.ok to be no
    expect rejected.reason to be "aux_disabled"
    expect rejected.controller.pending to be ""
    expect rejected.controller.acks to be 0
    expect rejected.controller.dropped to be 1
    set aux_on to SimPs2Keyboard.controller_new()
    set aux_on.aux_enabled to yes
    set cmd2 to SimPs2Keyboard.controller_command(aux_on, PS2_CMD_WRITE_AUX_OUT)
    set accepted to SimPs2Keyboard.controller_write_data(cmd2.controller, 1)
    expect accepted.ok to be yes
    expect accepted.reason to be "write_aux_out"
    expect accepted.controller.acks to be 1
    expect accepted.controller.dropped to be 0
end
test "ps2-keyboard-irq: byte-stream fuzz keeps state bounded and results consistent"
    import SimPs2Keyboard
    set seeds to [7, 911]
    set seed_i to 0
    while seed_i < length(seeds)
        set seed to seeds[seed_i]
        set kbd to SimPs2Keyboard.keyboard_new()
        set index to 0
        while index < 160
            set seed_hi to floor(seed / 65536)
            set seed_lo to seed - seed_hi * 65536
            set mid to (seed_hi * 20077 + seed_lo * 16838) % 32768
            set seed to (seed_lo * 20077 + mid * 65536 + 12345) % 2147483648
            set byte to seed % 256
            set sent to SimPs2Keyboard.keyboard_send_byte(kbd, byte)
            expect sent.ok to be yes
            expect sent.value to be byte
            set kbd to sent.keyboard
            if SimPs2Keyboard.keyboard_has_irq(kbd) is 1 then
                set serviced to SimPs2Keyboard.keyboard_irq(kbd)
                set kbd to serviced.keyboard
                if serviced.ok is yes then
                    set joined to ""
                    set ev_i to 0
                    while ev_i < length(serviced.events)
                        set ev to serviced.events[ev_i]
                        if ev is not nothing then
                            if is_text(ev.text) is yes then
                                set joined to joined + ev.text
                            end
                        end
                        set ev_i to ev_i + 1
                    end
                    expect serviced.text to be joined
                    expect serviced.count to be length(serviced.events)
                end
            end
            expect length(kbd.events) <= PS2_EVENT_CAP to be yes
            expect length(kbd.queue) <= PS2_QUEUE_CAP to be yes
            expect length(kbd.inbox) <= PS2_KBD_INBOX_CAP to be yes
            expect length(kbd.typed) <= PS2_TYPED_CAP to be yes
            expect kbd.queue_index >= 0 to be yes
            expect kbd.queue_index <= length(kbd.queue) to be yes
            expect SimPs2Keyboard.controller_pending_output(kbd.controller) <= 1 to be yes
            set index to index + 1
        end
        set seed_i to seed_i + 1
    end
end
test "ps2-keyboard-irq: over-cap events in corrupted state are clamped with overflow accounting"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set i to 0
    while i < 4100
        set kbd.events to push(kbd.events, {code: 28, raw: 28, name: "a", scan_set: 2, pressed: yes, extended: no, shift: no, ctrl: no, alt: no, caps: no, text: "a"})
        set i to i + 1
    end
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    expect length(sane.events) to be 4096
    expect sane.overflow to be 4
end
test "ps2-keyboard-irq: fractional keyboard_name code is rejected fail-closed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    expect SimPs2Keyboard.keyboard_name(kbd, 1.5, no) to be ""
    expect SimPs2Keyboard.keyboard_name(kbd, -1, no) to be ""
end
test "ps2-keyboard-irq: response flag corruption does not misclassify controller bytes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.response_flags to [1]
    set kbd.controller to ctrl
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.ok to be no
    expect serviced.reason to be "bad_controller_state"
    expect serviced.count to be 0
    expect serviced.text to be ""
    expect serviced.keyboard.controller.response_flags to be []
    expect serviced.keyboard.failed_closed to be yes
    expect SimPs2Keyboard.keyboard_has_irq(serviced.keyboard) to be 0
    set post to SimPs2Keyboard.keyboard_read_char(serviced.keyboard)
    expect post.ok to be no
    expect post.reason to be "fail_closed"
end
test "ps2-keyboard-irq: empty output buffer with stale bat_pending still surfaces BAT"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.bat_pending to yes
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be yes
    expect read.value to be 170
    expect read.reason to be "bat"
    expect read.response to be yes
    expect read.controller.bat_pending to be no
    expect SimPs2Keyboard.controller_pending_output(read.controller) to be 0
end
test "ps2-keyboard-irq: controller command is rejected while a data command is pending"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set pending to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    expect pending.reason to be "pending_config"
    set blocked to SimPs2Keyboard.controller_command(pending.controller, PS2_CMD_READ_CONFIG)
    expect blocked.ok to be no
    expect blocked.reason to be "command_pending"
    expect blocked.controller.pending to be "write_config"
    expect blocked.controller.dropped to be 1
    set applied to SimPs2Keyboard.controller_write_data(blocked.controller, 1)
    expect applied.ok to be yes
    expect applied.reason to be "write_config"
    expect applied.controller.pending to be ""
end
test "ps2-keyboard-irq: controller sane bounds oversized out and response flags with drop accounting"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set big_out to []
    set big_flags to []
    repeat 3000 times
        set big_out to push(big_out, 28)
        set big_flags to push(big_flags, yes)
    end
    set ctrl.out to big_out
    set ctrl.response_flags to big_flags
    set sane to SimPs2Keyboard.controller_note_irq(ctrl)
    expect length(sane.out) to be PS2_OUT_CAP
    expect length(sane.response_flags) to be PS2_OUT_CAP
    expect sane.dropped to be 3000 - PS2_OUT_CAP
    expect sane.overrun to be yes
    expect SimPs2Keyboard.controller_pending_output(sane) to be PS2_OUT_CAP
end
test "ps2-keyboard-irq: keyboard_irq fails closed when output and response flags desync"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.out to [28]
    set ctrl.response_flags to []
    set kbd.controller to ctrl
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.ok to be no
    expect serviced.reason to be "bad_controller_state"
    expect serviced.count to be 0
    expect serviced.text to be ""
    expect serviced.keyboard.typed to be ""
    expect serviced.keyboard.bytes to be 0
    expect serviced.keyboard.failed_closed to be yes
    expect serviced.keyboard.controller.out to be []
    expect serviced.keyboard.controller.response_flags to be []
    expect serviced.keyboard.controller.dropped to be 1
    expect serviced.keyboard.dropped to be 1
    expect SimPs2Keyboard.keyboard_has_irq(serviced.keyboard) to be 0
    set pending_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set pending_ctrl to pending_kbd.controller
    set pending_ctrl.out to []
    set pending_ctrl.response_flags to [yes, yes]
    set pending_kbd.controller to pending_ctrl
    set pending_serviced to SimPs2Keyboard.keyboard_irq(pending_kbd)
    expect pending_serviced.ok to be no
    expect pending_serviced.reason to be "bad_controller_state"
    expect pending_serviced.count to be 0
    expect pending_serviced.keyboard.controller.response_flags to be []
    expect pending_serviced.keyboard.controller.out to be []
end
test "ps2-keyboard-irq: disabled controller drops buffered responses without attesting"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.keyboard_enabled to no
    set ctrl.self_test_ok to no
    set ctrl.bat_pending to yes
    set ctrl.out to []
    set ctrl.response_flags to []
    set kbd.controller to ctrl
    set services_before to SimPs2Keyboard.keyboard_stats(kbd).dropped
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.ok to be no
    expect serviced.reason to be "keyboard_disabled"
    expect serviced.keyboard.controller.bat_pending to be no
    expect serviced.keyboard.controller.self_test_ok to be no
    expect SimPs2Keyboard.keyboard_stats(serviced.keyboard).dropped to be services_before + 1
end
test "ps2-keyboard-irq: controller sane bounds orphaned response flags without inventing bytes"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set big_flags to []
    repeat 3000 times
        set big_flags to push(big_flags, yes)
    end
    set ctrl.out to []
    set ctrl.response_flags to big_flags
    set sane to SimPs2Keyboard.controller_note_irq(ctrl)
    expect length(sane.out) to be 0
    expect length(sane.response_flags) to be 0
    expect sane.overrun to be yes
    expect sane.dropped to be 0
    set read to SimPs2Keyboard.controller_read_data(sane)
    expect read.ok to be no
    expect read.reason to be "empty"
    expect length(read.controller.out) to be 0
    expect length(read.controller.response_flags) to be 0
end
test "ps2-keyboard-irq: controller sane bounding is idempotent across repeated normalization"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set big_out to []
    set big_flags to []
    repeat 3000 times
        set big_out to push(big_out, 28)
        set big_flags to push(big_flags, no)
    end
    set ctrl.out to big_out
    set ctrl.response_flags to big_flags
    set first to SimPs2Keyboard.controller_note_irq(ctrl)
    expect length(first.out) to be PS2_OUT_CAP
    expect length(first.response_flags) to be PS2_OUT_CAP
    expect first.dropped to be 3000 - PS2_OUT_CAP
    set second to SimPs2Keyboard.controller_note_irq(first)
    expect length(second.out) to be PS2_OUT_CAP
    expect length(second.response_flags) to be PS2_OUT_CAP
    expect second.dropped to be first.dropped
    expect second.overrun to be yes
end

test "ps2-keyboard-irq: pause abort replay re-enters the prefix-aware decoder"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [20, 240]
    set kbd.pause_remaining to 1
    set kbd.pause_buffer to [225]
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect length(decoded.events) to be 1
    expect decoded.events[0].name to be "a"
    expect decoded.events[0].extended to be no
    expect decoded.keyboard.unknown to be 0
    expect decoded.keyboard.extended to be no
    expect decoded.keyboard.pause_remaining to be 0
end
test "ps2-keyboard-irq: aborted pause prefix replay does not decode E1 or F0 as data"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [20, 240, 119]
    set kbd.pause_remaining to 3
    set kbd.pause_buffer to [20, 119, 225, 240]
    set aborted to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect aborted.ok to be yes
    expect aborted.text to be "a"
    expect length(aborted.events) to be 1
    expect aborted.events[0].name to be "a"
    expect aborted.keyboard.pause_remaining to be 0
    expect aborted.keyboard.unknown to be 0
    expect aborted.keyboard.makes to be 1
    expect aborted.keyboard.breaks to be 0
    set i to 0
    while i < length(aborted.events)
        expect aborted.events[i].name is not "unknown" to be yes
        set i to i + 1
    end
end
test "ps2-keyboard-irq: break prefix pending before pause is recovered on abort"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set brk to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_BREAK_SET2)
    expect brk.keyboard.break_pending to be yes
    set paused to SimPs2Keyboard.keyboard_decode(brk.keyboard, PS2_PREFIX_PAUSE)
    expect paused.reason to be "pause"
    expect paused.keyboard.break_pending to be yes
    expect paused.keyboard.pause_remaining to be 7
    set aborted to SimPs2Keyboard.keyboard_decode(paused.keyboard, 28)
    expect aborted.ok to be yes
    expect aborted.event.name to be "a"
    expect aborted.event.pressed to be no
    expect aborted.text to be ""
    expect aborted.keyboard.break_pending to be no
    expect aborted.keyboard.makes to be 0
    expect aborted.keyboard.breaks to be 1
end
test "ps2-keyboard-irq: extended prefix pending before pause is recovered on abort"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    expect ext.keyboard.extended to be yes
    set paused to SimPs2Keyboard.keyboard_decode(ext.keyboard, PS2_PREFIX_PAUSE)
    expect paused.reason to be "pause"
    expect paused.keyboard.extended to be yes
    set aborted to SimPs2Keyboard.keyboard_decode(paused.keyboard, 117)
    expect aborted.ok to be yes
    expect aborted.event.name to be "up"
    expect aborted.event.extended to be yes
    expect aborted.keyboard.extended to be no
    expect aborted.keyboard.unknown to be 0
end
test "ps2-keyboard-irq: pending prefix is consumed by a completed pause"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set ext to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_EXTENDED)
    set paused to SimPs2Keyboard.keyboard_decode(ext.keyboard, PS2_PREFIX_PAUSE)
    set cur to paused.keyboard
    set seq to [20, 119, 225, 240, 20, 240, 119]
    set i to 0
    while i < length(seq)
        set step to SimPs2Keyboard.keyboard_decode(cur, seq[i])
        expect step.reason to be "skipped"
        set cur to step.keyboard
        set i to i + 1
    end
    expect cur.pause_remaining to be 0
    expect cur.extended to be no
    expect cur.break_pending to be no
    expect cur.makes to be 0
    expect cur.breaks to be 0
    expect cur.unknown to be 0
end
test "ps2-keyboard-irq: decode entry clamps tampered event and inbox caps"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set events to []
    repeat PS2_EVENT_CAP + 3 times
        set events to push(events, 0)
    end
    set inbox to []
    repeat PS2_KBD_INBOX_CAP + 2 times
        set inbox to push(inbox, 28)
    end
    set kbd.events to events
    set kbd.inbox to inbox
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect length(decoded.keyboard.events) to be PS2_EVENT_CAP
    expect length(decoded.keyboard.inbox) to be PS2_KBD_INBOX_CAP
    expect decoded.keyboard.overflow to be 4
    expect decoded.keyboard.dropped to be 2
    expect decoded.keyboard.makes to be 1
end
test "ps2-keyboard-irq: controller error drains resync the irq line counter"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.irq_level to 1
    set ctrl.out to [28]
    set ctrl.response_flags to []
    set kbd.controller to ctrl
    set irqs_before to ctrl.irqs
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.ok to be no
    expect serviced.reason to be "bad_controller_state"
    expect serviced.keyboard.controller.irq_level to be 0
    expect serviced.keyboard.controller.irqs to be irqs_before
    expect serviced.keyboard.failed_closed to be yes
    set sent to SimPs2Keyboard.keyboard_send(serviced.keyboard, 28)
    expect sent.ok to be no
    expect sent.reason to be "fail_closed"
    expect sent.keyboard.controller.irq_level to be 0
    expect sent.keyboard.controller.irqs to be irqs_before
end
test "ps2-keyboard-irq: disabled error drain resyncs the irq line counter"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set dis to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    expect dis.ok to be yes
    expect dis.controller.keyboard_enabled to be no
    expect dis.controller.config to be 17
    set ctrl to dis.controller
    set ctrl.irq_level to 1
    set ctrl.out to [30]
    set ctrl.response_flags to [no]
    set kbd.controller to ctrl
    set irqs_before to ctrl.irqs
    set serviced to SimPs2Keyboard.keyboard_irq(kbd)
    expect serviced.ok to be no
    expect serviced.reason to be "keyboard_disabled"
    expect serviced.keyboard.controller.irq_level to be 0
    expect length(serviced.keyboard.controller.out) to be 0
    set enable to SimPs2Keyboard.controller_command(serviced.keyboard.controller, PS2_CMD_ENABLE_KBD)
    set recovered to serviced.keyboard
    set recovered.controller to enable.controller
    set recovered.attest_token to enable.controller.self_test_token
    set sent to SimPs2Keyboard.keyboard_send(recovered, 28)
    expect sent.ok to be yes
    expect sent.keyboard.controller.irq_level to be 1
    expect sent.keyboard.controller.irqs to be irqs_before + 1
end
test "ps2-keyboard-irq: controller config and output are byte bounded"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.config to 300
    set read_cfg to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_READ_CONFIG)
    expect read_cfg.ok to be yes
    expect read_cfg.response to be 44
    expect read_cfg.controller.config to be 44
    set out_ctrl to SimPs2Keyboard.controller_new()
    set out_ctrl.out to [300, -1, 28, "bad", 2.5]
    set out_ctrl.response_flags to [yes, no, yes, no, yes]
    set sane to SimPs2Keyboard.controller_note_irq(out_ctrl)
    expect sane.overrun to be yes
    expect sane.dropped >= 4 to be yes
    expect sane.out to be [28]
    expect length(sane.out) to be PS2_OUT_CAP
    set read to SimPs2Keyboard.controller_read_data(out_ctrl)
    expect read.ok to be yes
    expect read.value to be 28
    expect read.response to be yes
    expect length(read.controller.out) to be 0
    set wrapped to SimPs2Keyboard.controller_new()
    set wrapped.out to [300, -1, 256, -256]
    set wrapped.response_flags to [yes, yes, yes, yes]
    set wrapped_sane to SimPs2Keyboard.controller_note_irq(wrapped)
    expect length(wrapped_sane.out) to be 0
    expect wrapped_sane.dropped to be 4
    expect wrapped_sane.overrun to be yes
    set wrapped_read to SimPs2Keyboard.controller_read_data(wrapped)
    expect wrapped_read.ok to be no
    expect wrapped_read.reason to be "empty"
    expect length(wrapped_read.controller.out) to be 0
end
test "ps2-keyboard-irq: truthy fail-closed and set-error flags cannot be bypassed"
    import SimPs2Keyboard
    set closed_text to SimPs2Keyboard.keyboard_new()
    set closed_text.failed_closed to "yes"
    set closed_text_decode to SimPs2Keyboard.keyboard_decode(closed_text, 28)
    expect closed_text_decode.ok to be no
    expect closed_text_decode.reason to be "fail_closed"
    expect closed_text_decode.keyboard.failed_closed to be yes
    set closed_one to SimPs2Keyboard.keyboard_new()
    set closed_one.failed_closed to 1
    set closed_one_decode to SimPs2Keyboard.keyboard_decode(closed_one, 28)
    expect closed_one_decode.ok to be no
    expect closed_one_decode.reason to be "fail_closed"
    expect closed_one_decode.keyboard.failed_closed to be yes
    set err_text to SimPs2Keyboard.keyboard_new()
    set err_text.set_error to "true"
    set err_text_decode to SimPs2Keyboard.keyboard_decode(err_text, 28)
    expect err_text_decode.ok to be no
    expect err_text_decode.reason to be "bad_scancode_set"
    set err_one to SimPs2Keyboard.keyboard_new()
    set err_one.set_error to 1
    set err_one_decode to SimPs2Keyboard.keyboard_decode(err_one, 28)
    expect err_one_decode.ok to be no
    expect err_one_decode.reason to be "bad_scancode_set"
end

test "ps2-keyboard-irq: output sanitizing cannot mask a response flag desync"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, "bad", 30]
    set ctrl.response_flags to [no, yes]
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be no
    expect read.reason to be "bad_controller_state"
    expect length(read.controller.out) to be 0
    expect length(read.controller.response_flags) to be 0
    expect read.controller.dropped >= 3 to be yes
    expect read.controller.overrun to be yes
end
test "ps2-keyboard-irq: primitive list and scalar helpers reject malformed values"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_list_set([1, 2, 3], 1, 9) to be [1, 9, 3]
    expect SimPs2Keyboard.pk_list_set([1, 2, 3], 9, 9) to be [1, 2, 3]
    set popped to SimPs2Keyboard.pk_pop([7, 8])
    expect popped.ok to be yes
    expect popped.value to be 7
    expect popped.items to be [8]
    set empty to SimPs2Keyboard.pk_pop([])
    expect empty.ok to be no
    expect empty.reason to be "empty"
    expect SimPs2Keyboard.pk_clamped_index(nothing, 5) to be 0
    expect SimPs2Keyboard.pk_clamped_index(-3, 5) to be 0
    expect SimPs2Keyboard.pk_clamped_index(2.5, 5) to be 0
    expect SimPs2Keyboard.pk_clamped_index(9, 5) to be 5
    expect SimPs2Keyboard.pk_clamped_index(3, 5) to be 3
    expect SimPs2Keyboard.pk_ensure_list("x") to be []
    expect SimPs2Keyboard.pk_ensure_text(5) to be ""
    expect SimPs2Keyboard.pk_ensure_count(-1) to be 0
    expect SimPs2Keyboard.pk_ensure_count(1.5) to be 0
    expect SimPs2Keyboard.pk_ensure_count("x") to be 0
    expect SimPs2Keyboard.pk_ensure_count(4) to be 4
    expect SimPs2Keyboard.pk_cap_text("abcdef", 3) to be "abc"
    expect SimPs2Keyboard.pk_cap_text(5, 3) to be ""
end
test "ps2-keyboard-irq: pause and byte containers discard malformed or oversized state"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_byte_list(nothing).ok to be no
    expect SimPs2Keyboard.pk_byte_list([1, 2]).ok to be yes
    expect SimPs2Keyboard.pk_byte_list([1, 2]).items to be [1, 2]
    expect SimPs2Keyboard.pk_byte_list([1, 256]).ok to be no
    set big to []
    repeat PS2_PAUSE_CAP + 1 times
        set big to push(big, 1)
    end
    expect SimPs2Keyboard.pk_byte_list(big).ok to be no
    set malformed to SimPs2Keyboard.keyboard_new()
    set malformed.pause_remaining to 2
    set malformed.pause_expected to "bad"
    set malformed.pause_buffer to [3]
    set sane to SimPs2Keyboard.pk_pause_sane(malformed)
    expect sane.pause_remaining to be 0
    expect sane.pause_expected to be []
    expect sane.pause_buffer to be []
    set short to SimPs2Keyboard.keyboard_new()
    set short.pause_remaining to 5
    set short.pause_expected to [1, 2]
    set short.pause_buffer to [3, 4]
    set clamped to SimPs2Keyboard.pk_pause_sane(short)
    expect clamped.pause_remaining to be 0
    expect clamped.pause_expected to be []
    expect clamped.pause_buffer to be []
    set consistent to SimPs2Keyboard.keyboard_new()
    set consistent.pause_remaining to 2
    set consistent.pause_expected to [240, 119]
    set consistent.pause_buffer to [20, 119, 225, 240, 20]
    set consistent.pause_seq to [20, 119, 225, 240, 20, 240, 119]
    set kept to SimPs2Keyboard.pk_pause_sane(consistent)
    expect kept.pause_remaining to be 2
    expect kept.pause_expected to be [240, 119]
    expect kept.pause_buffer to be [20, 119, 225, 240, 20]
end
test "ps2-keyboard-irq: queue helpers clamp cursors and admit past a full ring"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b"]
    set kbd.queue_index to 1
    expect SimPs2Keyboard.pk_queue_pending(kbd) to be 1
    set kbd.queue_index to 99
    expect SimPs2Keyboard.pk_queue_pending(kbd) to be 0
    set kbd.queue_index to 1
    set compacted to SimPs2Keyboard.pk_queue_compact(kbd)
    expect compacted.queue to be ["b"]
    expect compacted.queue_index to be 0
    set admitted to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "x")
    expect admitted.ok to be yes
    expect admitted.evicted to be no
    expect admitted.keyboard.queue to be ["x"]
    set full to SimPs2Keyboard.keyboard_new()
    set full.queue to []
    repeat PS2_QUEUE_CAP times
        set full.queue to push(full.queue, "a")
    end
    set rejected to SimPs2Keyboard.pk_queue_admit(full, "b")
    expect rejected.ok to be yes
    expect rejected.evicted to be no
    expect rejected.overflowed to be yes
    expect rejected.reason to be "overflow"
    expect length(rejected.keyboard.queue) to be PS2_QUEUE_CAP
    expect rejected.keyboard.queue[0] to be "a"
    expect rejected.keyboard.queue[PS2_QUEUE_CAP - 1] to be "a"
    expect rejected.keyboard.dropped to be 1
    expect rejected.keyboard.overflow to be 1
end
test "ps2-keyboard-irq: bit and count predicates reject fractional and out-of-range values"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_valid_bit_index(0) to be yes
    expect SimPs2Keyboard.pk_valid_bit_index(52) to be yes
    expect SimPs2Keyboard.pk_valid_bit_index(64) to be no
    expect SimPs2Keyboard.pk_valid_bit_index(-1) to be no
    expect SimPs2Keyboard.pk_valid_bit_index(1.5) to be no
    expect SimPs2Keyboard.pk_valid_bit_index(nothing) to be no
    expect SimPs2Keyboard.pk_valid_mask(0) to be yes
    expect SimPs2Keyboard.pk_valid_mask(-1) to be no
    expect SimPs2Keyboard.pk_valid_mask(1.5) to be no
    expect SimPs2Keyboard.pk_valid_mask("x") to be no
    expect SimPs2Keyboard.pk_is_bool(yes) to be yes
    expect SimPs2Keyboard.pk_is_bool(no) to be yes
    expect SimPs2Keyboard.pk_is_bool(1) to be no
    expect SimPs2Keyboard.pk_is_count(0) to be yes
    expect SimPs2Keyboard.pk_is_count(-1) to be no
    expect SimPs2Keyboard.pk_is_count(1.5) to be no
    expect SimPs2Keyboard.pk_is_count("x") to be no
end
test "ps2-keyboard-irq: flag normalization and list slicing handle bad shapes"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_normalize_flag(yes) to be yes
    expect SimPs2Keyboard.pk_normalize_flag(no) to be no
    expect SimPs2Keyboard.pk_normalize_flag(1) to be no
    expect SimPs2Keyboard.pk_normalize_flag("yes") to be no
    expect SimPs2Keyboard.pk_normalize_flag("true") to be no
    expect SimPs2Keyboard.pk_normalize_flag(0) to be no
    expect SimPs2Keyboard.pk_normalize_flag("no") to be no
    expect SimPs2Keyboard.pk_normalize_flag(nothing) to be no
    expect SimPs2Keyboard.pk_normalize_flags([yes, no, 0, "true", nothing]) to be [yes, no, no, no, no]
    expect SimPs2Keyboard.pk_normalize_flags("bad") to be []
    expect SimPs2Keyboard.pk_head_list([1, 2, 3], 2) to be [1, 2]
    expect SimPs2Keyboard.pk_head_list([1, 2], 5) to be [1, 2]
    expect SimPs2Keyboard.pk_tail_list([1, 2, 3], 5) to be []
    expect SimPs2Keyboard.pk_tail_list([1, 2, 3], 1) to be [2, 3]
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 1, [0, 1]) to be [0, 1, 3]
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 9, [0]) to be [0]
end
test "ps2-keyboard-irq: byte wrapping and byte predicates reject non-integral input"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_byte_wrap(256) to be 0
    expect SimPs2Keyboard.pk_byte_wrap(-1) to be 255
    expect SimPs2Keyboard.pk_byte_wrap(257) to be 1
    expect SimPs2Keyboard.pk_byte_wrap(1.5) to be 1.5
    expect SimPs2Keyboard.pk_byte_wrap("x") to be "x"
    expect SimPs2Keyboard.pk_is_byte(0) to be yes
    expect SimPs2Keyboard.pk_is_byte(255) to be yes
    expect SimPs2Keyboard.pk_is_byte(256) to be no
    expect SimPs2Keyboard.pk_is_byte(-1) to be no
    expect SimPs2Keyboard.pk_is_byte(1.5) to be no
    expect SimPs2Keyboard.pk_is_byte("x") to be no
end
test "ps2-keyboard-irq: character helpers reject unknown and multi-character names"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_is_letter_name("a") to be yes
    expect SimPs2Keyboard.pk_is_letter_name("A") to be no
    expect SimPs2Keyboard.pk_is_letter_name("ab") to be no
    expect SimPs2Keyboard.pk_is_letter_name("") to be no
    expect SimPs2Keyboard.pk_base_char("keypad_add") to be "+"
    expect SimPs2Keyboard.pk_base_char("space") to be " "
    expect SimPs2Keyboard.pk_base_char("a") to be "a"
    expect SimPs2Keyboard.pk_base_char("unknown") to be ""
    expect SimPs2Keyboard.pk_shift_char("a") to be "A"
    expect SimPs2Keyboard.pk_shift_char("1") to be "!"
    expect SimPs2Keyboard.pk_shift_char("space") to be " "
    expect SimPs2Keyboard.pk_shift_char("keypad_add") to be "+"
    expect SimPs2Keyboard.pk_shift_char("keypad_sub") to be "-"
    expect SimPs2Keyboard.pk_shift_char("keypad_mul") to be "*"
    expect SimPs2Keyboard.pk_shift_char("keypad_div") to be "/"
    expect SimPs2Keyboard.pk_shift_char("keypad_decimal") to be "."
    expect SimPs2Keyboard.pk_shift_char("keypad_0") to be "0"
    expect SimPs2Keyboard.pk_shift_char("keypad_1") to be "1"
    expect SimPs2Keyboard.pk_shift_char("keypad_2") to be "2"
    expect SimPs2Keyboard.pk_shift_char("keypad_3") to be "3"
    expect SimPs2Keyboard.pk_shift_char("keypad_4") to be "4"
    expect SimPs2Keyboard.pk_shift_char("keypad_5") to be "5"
    expect SimPs2Keyboard.pk_shift_char("keypad_6") to be "6"
    expect SimPs2Keyboard.pk_shift_char("keypad_7") to be "7"
    expect SimPs2Keyboard.pk_shift_char("keypad_8") to be "8"
    expect SimPs2Keyboard.pk_shift_char("keypad_9") to be "9"
    expect SimPs2Keyboard.pk_shift_char("keypad_enter") to be "\n"
end
test "ps2-keyboard-irq: name tables and keypad classifier expose bounded lookups"
    import SimPs2Keyboard
    set n2 to SimPs2Keyboard.pk_set2_names()
    expect length(n2) to be 128
    expect n2[28] to be "a"
    expect n2[105] to be "keypad_1"
    expect n2[0] to be ""
    set kp to SimPs2Keyboard.pk_set1_keypad_names()
    expect kp[71] to be "keypad_7"
    set ext to SimPs2Keyboard.pk_set2_ext_names()
    expect ext[105] to be "end"
    set s1 to SimPs2Keyboard.pk_set1_names()
    expect s1[30] to be "a"
    set x1 to SimPs2Keyboard.pk_set1_ext_names()
    expect x1[28] to be "keypad_enter"
    expect SimPs2Keyboard.pk_set2_keypad_code(105) to be yes
    expect SimPs2Keyboard.pk_set2_keypad_code(100) to be no
    expect SimPs2Keyboard.pk_set2_keypad_code(1.5) to be no
    expect SimPs2Keyboard.pk_name_at(n2, 1.5) to be ""
    expect SimPs2Keyboard.pk_name_at("bad", 1) to be ""
    expect SimPs2Keyboard.pk_name_at(n2, 999) to be ""
end
test "ps2-keyboard-irq: controller aliases and push helpers fail closed when disabled or full"
    import SimPs2Keyboard
    expect SimPs2Keyboard.new_controller().kind to be "i8042"
    expect SimPs2Keyboard.ps2_new().kind to be "i8042"
    expect SimPs2Keyboard.pk_is_controller(SimPs2Keyboard.controller_new()) to be yes
    expect SimPs2Keyboard.pk_is_controller(SimPs2Keyboard.keyboard_new()) to be no
    expect SimPs2Keyboard.pk_is_controller({}) to be no
    expect SimPs2Keyboard.pk_controller_shape({kind: "i8042"}) to be no
    expect SimPs2Keyboard.pk_controller_shape({kind: "other"}) to be no
    expect SimPs2Keyboard.pk_controller_sane(nothing).kind to be "i8042"
    expect SimPs2Keyboard.pk_ensure_controller("bad").kind to be "i8042"
    set bad to SimPs2Keyboard.controller_try_push_marked(SimPs2Keyboard.controller_new(), 1.5, no)
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.controller.dropped to be 1
    set full to SimPs2Keyboard.controller_new()
    set full.out to [28]
    set full.response_flags to [no]
    set over to SimPs2Keyboard.controller_try_push_marked(full, 29, no)
    expect over.ok to be no
    expect over.reason to be "overrun"
    expect over.controller.overrun to be yes
    expect over.controller.dropped to be 1
    set off to SimPs2Keyboard.controller_new()
    set off.keyboard_enabled to no
    set disabled to SimPs2Keyboard.controller_try_push_output(off, 28)
    expect disabled.ok to be no
    expect disabled.reason to be "keyboard_disabled"
    set pushed to SimPs2Keyboard.controller_push_output(off, 28)
    expect SimPs2Keyboard.controller_has_output(pushed) to be no
    set resp to SimPs2Keyboard.controller_try_push_response(SimPs2Keyboard.controller_new(), 85)
    expect resp.ok to be yes
    expect SimPs2Keyboard.controller_has_output(resp.controller) to be yes
    set read to SimPs2Keyboard.controller_read(resp.controller)
    expect read.ok to be yes
    expect read.value to be 85
    expect read.response to be yes
end
test "ps2-keyboard-irq: keyboard aliases and sane wrappers normalize wrong-kind input"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.new_keyboard()
    expect kbd.kind to be "ps2-keyboard"
    expect SimPs2Keyboard.pk_keyboard_shape(kbd) to be yes
    expect SimPs2Keyboard.pk_keyboard_shape(SimPs2Keyboard.controller_new()) to be no
    expect SimPs2Keyboard.pk_keyboard_shape(nothing) to be no
    expect SimPs2Keyboard.pk_keyboard_sane(nothing).kind to be "ps2-keyboard"
    expect SimPs2Keyboard.keyboard_sane("bad").kind to be "ps2-keyboard"
end
test "ps2-keyboard-irq: decode core replay and pause clear stay internally consistent"
    import SimPs2Keyboard
    set core to SimPs2Keyboard.pk_decode_core(SimPs2Keyboard.keyboard_new(), 28)
    expect core.ok to be yes
    expect core.event.name to be "a"
    expect core.event.pressed to be yes
    expect core.text to be "a"
    expect core.keyboard.queue to be ["a"]
    set replay to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), [28, 240, 28])
    expect replay.ok to be yes
    expect length(replay.events) to be 2
    expect replay.events[0].pressed to be yes
    expect replay.events[1].pressed to be no
    expect replay.text to be "a"
    set paused to SimPs2Keyboard.keyboard_new()
    set paused.pause_remaining to 2
    set paused.pause_expected to [1, 2]
    set paused.pause_buffer to [3]
    set cleared to SimPs2Keyboard.pk_decode_clear_pause(paused)
    expect cleared.pause_remaining to be 0
    expect cleared.pause_expected to be []
    expect cleared.pause_buffer to be []
    set mods to SimPs2Keyboard.keyboard_new()
    set mods.shift to yes
    set mods.ctrl to yes
    set mods.alt to yes
    set mods.caps to yes
    set mods.num to yes
    set mods.scroll to yes
    set mods.leds to 7
    set reset to SimPs2Keyboard.pk_reset_modifier_state(mods)
    expect reset.shift to be no
    expect reset.ctrl to be no
    expect reset.alt to be no
    expect reset.caps to be no
    expect reset.num to be no
    expect reset.scroll to be no
    expect reset.leds to be 0
end
test "ps2-keyboard-irq: machine shape wrappers recover malformed machines and counters"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_machine_shape(nothing) to be no
    expect SimPs2Keyboard.pk_machine_shape({kind: "ps2-keyboard-machine"}) to be yes
    expect SimPs2Keyboard.pk_machine_shape({kind: "i8042"}) to be no
    set sane to SimPs2Keyboard.pk_machine_sane({kind: "ps2-keyboard-machine", keyboard: nothing, irqs: "x", handled: -1})
    expect sane.kind to be "ps2-keyboard-machine"
    expect sane.keyboard.kind to be "ps2-keyboard"
    expect sane.irq to be 1
    expect sane.vector to be 33
    expect sane.data_port to be 96
    expect sane.status_port to be 100
    expect sane.command_port to be 100
    expect sane.mouse_irq to be 12
    expect sane.irqs to be 0
    expect sane.handled to be 0
end
test "ps2-keyboard-irq: queue admit rejects non-text and caps long entries"
    import SimPs2Keyboard
    set numeric to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), 42)
    expect numeric.ok to be no
    expect numeric.reason to be "bad_text"
    expect numeric.keyboard.queue to be []
    set nil_admit to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), nothing)
    expect nil_admit.ok to be no
    expect nil_admit.reason to be "bad_text"
    expect nil_admit.keyboard.queue to be []
    set list_admit to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), [1, 2, 3])
    expect list_admit.ok to be no
    expect list_admit.reason to be "bad_text"
    expect list_admit.keyboard.queue to be []
    set long_entry to "abcdefghijklmnopqrstuvwxyz"
    set capped to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), long_entry)
    expect capped.ok to be yes
    expect length(capped.keyboard.queue[0]) to be PS2_QUEUE_ENTRY_CAP
end
test "ps2-keyboard-irq: decode helpers fail closed on malformed bytes and lists"
    import SimPs2Keyboard
    set bad_core to SimPs2Keyboard.pk_decode_core(SimPs2Keyboard.keyboard_new(), "x")
    expect bad_core.ok to be no
    expect bad_core.reason to be "bad_byte"
    expect bad_core.keyboard.dropped to be 1
    set bad_replay to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), [28, "bad", 28])
    expect bad_replay.ok to be no
    expect bad_replay.reason to be "bad_byte"
    expect bad_replay.events to be []
    set bad_float to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), [28, 2.5])
    expect bad_float.ok to be no
    expect bad_float.reason to be "bad_byte"
    set bad_neg to SimPs2Keyboard.pk_decode_core(SimPs2Keyboard.keyboard_new(), -1)
    expect bad_neg.ok to be no
    expect bad_neg.reason to be "bad_byte"
    set bad_nil to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), [nothing])
    expect bad_nil.ok to be no
    expect bad_nil.reason to be "bad_byte"
end
test "ps2-keyboard-irq: force drop clears response flags and repeated divergence stays bounded"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 30]
    set ctrl.response_flags to [yes]
    set sane to SimPs2Keyboard.controller_note_irq(ctrl)
    expect length(sane.out) to be 0
    expect length(sane.response_flags) to be 0
    expect sane.dropped to be 2
    expect sane.overrun to be yes
    set huge_count to PS2_SCAN_CAP + 10
    set huge to []
    repeat huge_count times
        set huge to push(huge, 28)
    end
    set huge_flags to []
    repeat huge_count times
        set huge_flags to push(huge_flags, yes)
    end
    set huge_ctrl to SimPs2Keyboard.controller_new()
    set huge_ctrl.out to huge
    set huge_ctrl.response_flags to huge_flags
    set bounded to SimPs2Keyboard.controller_note_irq(huge_ctrl)
    expect length(bounded.out) to be PS2_OUT_CAP
    expect length(bounded.response_flags) to be PS2_OUT_CAP
    expect bounded.dropped to be huge_count - PS2_OUT_CAP
    set repeat_ctrl to SimPs2Keyboard.controller_new()
    set repeat_ctrl.out to huge
    set repeat_ctrl.response_flags to []
    set first to SimPs2Keyboard.controller_note_irq(repeat_ctrl)
    set second to SimPs2Keyboard.controller_note_irq(first)
    expect length(first.out) to be 0
    expect length(first.response_flags) to be 0
    expect first.dropped to be huge_count
    expect first.overrun to be yes
    expect length(second.out) to be 0
    expect length(second.response_flags) to be 0
end
test "ps2-keyboard-irq: valid-length inconsistent pause buffers are discarded before replay"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_remaining to 2
    set kbd.pause_expected to [28, 90, 91]
    set kbd.pause_buffer to [30, 30]
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.event.name to be "a"
    expect length(decoded.events) to be 1
    expect decoded.keyboard.pause_remaining to be 0
    expect length(decoded.keyboard.pause_expected) to be 0
    expect length(decoded.keyboard.pause_buffer) to be 0
    expect decoded.keyboard.makes to be 1
    expect decoded.keyboard.typed to be "a"
    set stale to SimPs2Keyboard.keyboard_new()
    set stale.pause_remaining to 1
    set stale.pause_expected to [20, 240]
    set stale.pause_buffer to [30, 30, 30]
    set stale_decoded to SimPs2Keyboard.keyboard_decode(stale, 28)
    expect stale_decoded.text to be "a"
    expect length(stale_decoded.keyboard.pause_buffer) to be 0
    expect stale_decoded.keyboard.makes to be 1
end
test "ps2-keyboard-irq: pause history detects tampered consumed buffers"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set paused to SimPs2Keyboard.keyboard_decode(kbd, PS2_PREFIX_PAUSE)
    set first to SimPs2Keyboard.keyboard_decode(paused.keyboard, 20)
    set second to SimPs2Keyboard.keyboard_decode(first.keyboard, 119)
    expect second.keyboard.pause_buffer to be [20, 119]
    expect second.keyboard.pause_remaining to be 5
    set second_kbd to second.keyboard
    set second_kbd.pause_buffer to [30, 30]
    set decoded to SimPs2Keyboard.keyboard_decode(second_kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.event.name to be "a"
    expect length(decoded.keyboard.pause_buffer) to be 0
    expect length(decoded.keyboard.pause_expected) to be 0
    expect length(decoded.keyboard.pause_seq) to be 0
    expect decoded.keyboard.makes to be 1
    set partial to SimPs2Keyboard.keyboard_decode(paused.keyboard, 20)
    set partial_kbd to partial.keyboard
    set partial_kbd.pause_expected to [240, 119]
    set tampered to SimPs2Keyboard.keyboard_decode(partial_kbd, 28)
    expect tampered.text to be "a"
    expect length(tampered.keyboard.pause_expected) to be 0
    expect tampered.keyboard.makes to be 1
end
test "ps2-keyboard-irq: stale IRQ latch resyncs on empty reads and idle servicing"
    import SimPs2Keyboard
    set stale to SimPs2Keyboard.controller_new()
    set stale.irq_enabled to yes
    set stale.keyboard_enabled to yes
    set stale.irq_level to 1
    set stale.out to []
    set stale.response_flags to []
    set empty_read to SimPs2Keyboard.controller_read_data(stale)
    expect empty_read.ok to be no
    expect empty_read.reason to be "empty"
    expect empty_read.controller.irq_level to be 0
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.controller to stale
    set idle to SimPs2Keyboard.keyboard_irq(kbd)
    expect idle.ok to be yes
    expect idle.keyboard.controller.irq_level to be 0
    set before to idle.keyboard.controller.irqs
    set delivered to SimPs2Keyboard.controller_receive(idle.keyboard.controller, 28)
    expect delivered.ok to be yes
    expect delivered.controller.irq_level to be 1
    expect delivered.controller.irqs to be before + 1
end
test "ps2-keyboard-irq: aggregate modifiers reconcile with per-side latches"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.left_shift to yes
    set kbd.shift to no
    set kbd.right_ctrl to yes
    set kbd.ctrl to no
    set kbd.left_alt to yes
    set kbd.alt to no
    set mods to SimPs2Keyboard.keyboard_modifiers(kbd)
    expect mods.shift to be yes
    expect mods.ctrl to be yes
    expect mods.alt to be yes
    set stale to SimPs2Keyboard.keyboard_new()
    set stale.shift to yes
    set stale.ctrl to yes
    set stale.alt to yes
    set cleaned to SimPs2Keyboard.keyboard_modifiers(stale)
    expect cleaned.shift to be no
    expect cleaned.ctrl to be no
    expect cleaned.alt to be no
    set paired to SimPs2Keyboard.keyboard_new()
    set paired.left_shift to yes
    set paired.right_shift to yes
    set paired.left_ctrl to yes
    set paired.right_ctrl to yes
    set paired.left_alt to yes
    set paired.right_alt to yes
    set paired_mods to SimPs2Keyboard.keyboard_modifiers(paired)
    expect paired_mods.shift to be yes
    expect paired_mods.ctrl to be yes
    expect paired_mods.alt to be yes
end
test "ps2-keyboard-irq: read_line caps oversized multi-entry lines"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set entry to "abcdefghijklmnop"
    set q to []
    repeat PS2_QUEUE_CAP times
        set q to push(q, entry)
    end
    set q to push(q, "\n")
    set kbd.queue to q
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect length(line.text) to be PS2_QUEUE_CAP
    expect length(line.text) <= PS2_QUEUE_CAP to be yes
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
end
test "ps2-keyboard-irq: single-key decode preserves counters across fast and fallback paths"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.reason to be "ok"
    expect decoded.text to be "a"
    expect decoded.event.code to be 28
    expect decoded.event.raw to be 28
    expect decoded.event.name to be "a"
    expect decoded.event.text to be "a"
    expect decoded.event.scan_set to be 2
    expect decoded.event.pressed to be yes
    expect decoded.event.extended to be no
    expect decoded.event.shift to be no
    expect decoded.event.ctrl to be no
    expect decoded.event.alt to be no
    expect decoded.event.caps to be no
    expect length(decoded.events) to be 1
    expect decoded.events[0].name to be "a"
    expect decoded.keyboard.queue to be ["a"]
    expect decoded.keyboard.typed to be "a"
    expect decoded.keyboard.makes to be 1
    expect decoded.keyboard.bytes to be 1
    expect decoded.keyboard.last_event.name to be "a"
    set named to SimPs2Keyboard.keyboard_decode(decoded.keyboard, 41)
    expect named.text to be " "
    expect named.event.name to be "space"
    expect named.keyboard.queue to be ["a", " "]
    expect named.keyboard.typed to be "a "
    expect named.keyboard.makes to be 2
    expect named.keyboard.bytes to be 2
    set cursor to SimPs2Keyboard.keyboard_new()
    set cursor.queue to ["x", "y"]
    set cursor.queue_index to 1
    set advanced to SimPs2Keyboard.keyboard_decode(cursor, 28)
    expect advanced.ok to be yes
    expect advanced.keyboard.queue to be ["x", "y", "a"]
    expect advanced.keyboard.queue_index to be 1
    expect advanced.keyboard.typed to be "a"
end
test "ps2-keyboard-irq: keyboard_send_byte rejects malformed bytes and repairs keyboard shape"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set frac to SimPs2Keyboard.keyboard_send_byte(kbd, 1.5)
    expect frac.ok to be no
    expect frac.reason to be "bad_byte"
    expect frac.value to be 0
    expect frac.irq to be 0
    expect frac.keyboard.dropped to be 1
    set neg to SimPs2Keyboard.keyboard_send_byte(frac.keyboard, -1)
    expect neg.ok to be no
    expect neg.reason to be "bad_byte"
    expect neg.keyboard.dropped to be 2
    set big to SimPs2Keyboard.keyboard_send_byte(neg.keyboard, 256)
    expect big.ok to be no
    expect big.reason to be "bad_byte"
    expect big.keyboard.dropped to be 3
    set nil_byte to SimPs2Keyboard.keyboard_send(big.keyboard, nothing)
    expect nil_byte.ok to be no
    expect nil_byte.reason to be "bad_byte"
    expect nil_byte.keyboard.dropped to be 4
    set recovered to SimPs2Keyboard.keyboard_send_byte("bad", 28)
    expect recovered.ok to be no
    expect recovered.reason to be "bad_state"
    expect recovered.value to be 0
    expect recovered.keyboard.kind to be "ps2-keyboard"
    expect recovered.keyboard.bad_state to be yes
    expect recovered.keyboard.dropped to be 1
end
test "ps2-keyboard-irq: controller_read_status reports every status bit and hardens malformed input"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.self_test_ok to yes
    set ctrl.overrun to yes
    set ctrl.pending to "write_config"
    set ctrl.inbuf to 1
    set ctrl.keyboard_enabled to no
    set ctrl.last_was_command to yes
    set pushed to SimPs2Keyboard.controller_try_push_response(ctrl, PS2_SELFTEST_OK)
    expect pushed.ok to be yes
    set status to SimPs2Keyboard.controller_read_status(pushed.controller)
    expect status.ok to be yes
    expect status.value to be 91
    expect status.controller.reads to be 1
    expect status.controller.overrun to be yes
    set malformed to SimPs2Keyboard.controller_read_status({kind: "i8042", out: [], response_flags: [], reads: -2, overrun: "yes", keyboard_enabled: yes})
    expect malformed.ok to be no
    expect malformed.reason to be "bad_controller_state"
    expect malformed.value to be 0
    expect malformed.controller.kind to be "i8042"
    expect malformed.controller.reads to be 1
    expect malformed.controller.overrun to be no
    expect malformed.controller.bad_state to be yes
    set nil_status to SimPs2Keyboard.controller_read_status(nothing)
    expect nil_status.ok to be no
    expect nil_status.reason to be "bad_controller_state"
    expect nil_status.value to be 0
    expect nil_status.controller.kind to be "i8042"
    expect nil_status.controller.bad_state to be yes
    expect nil_status.controller.reads to be 1
end
test "ps2-keyboard-irq: machine wrappers propagate fail-closed and flush inbox accounting"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    set kbd to machine.keyboard
    set kbd.failed_closed to yes
    set machine.keyboard to kbd
    set blocked to SimPs2Keyboard.keyboard_machine_send(machine, 28)
    expect blocked.ok to be no
    expect blocked.reason to be "fail_closed"
    expect blocked.machine.irqs to be 0
    expect blocked.machine.handled to be 0
    expect blocked.keyboard.dropped to be 1
    expect blocked.keyboard.failed_closed to be yes
    set bytes to SimPs2Keyboard.keyboard_machine_send_bytes(blocked.machine, [28, 50])
    expect bytes.ok to be no
    expect bytes.reason to be "dropped"
    expect bytes.dropped to be 2
    expect bytes.machine.irqs to be 0
    expect bytes.keyboard.dropped to be 3
    set dirty to SimPs2Keyboard.keyboard_machine_new()
    set dirty_kbd to dirty.keyboard
    set dirty_kbd.inbox to [28, 29]
    set dirty_kbd.queue to ["a"]
    set dirty_kbd.typed to "a"
    set dirty_kbd.events to [0]
    set dirty.keyboard to dirty_kbd
    set flushed to SimPs2Keyboard.keyboard_machine_flush(dirty)
    expect flushed.ok to be yes
    expect flushed.machine.keyboard.inbox to be []
    expect flushed.machine.keyboard.queue to be []
    expect flushed.machine.keyboard.typed to be ""
    expect flushed.machine.keyboard.events to be []
    expect flushed.machine.keyboard.dropped to be 2
end
test "ps2-keyboard-irq: keyboard_led_byte encodes lock flags and ignores malformed booleans"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.scroll to yes
    set kbd.num to yes
    set kbd.caps to yes
    expect SimPs2Keyboard.keyboard_led_byte(kbd) to be 7
    set kbd.scroll to "yes"
    set kbd.num to 1
    set kbd.caps to yes
    expect SimPs2Keyboard.keyboard_led_byte(kbd) to be 4
    expect SimPs2Keyboard.keyboard_led_byte({kind: "ps2-keyboard"}) to be 0
end
test "ps2-keyboard-irq: gate wrappers reject uninitialized or failed-closed keyboards"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set gsend to SimPs2Keyboard.keyboard_gate_send(kbd, 28)
    expect gsend.ok to be no
    expect gsend.reason to be "bad_state"
    set gbytes to SimPs2Keyboard.keyboard_gate_send_bytes(kbd, [28, 50])
    expect gbytes.ok to be no
    expect gbytes.reason to be "bad_state"
    set girq to SimPs2Keyboard.keyboard_gate_irq(kbd)
    expect girq.ok to be no
    expect girq.reason to be "bad_state"
    set gchar to SimPs2Keyboard.keyboard_gate_read_char(kbd)
    expect gchar.ok to be no
    expect gchar.reason to be "bad_state"
    set gline to SimPs2Keyboard.keyboard_gate_read_line(kbd)
    expect gline.ok to be no
    expect gline.reason to be "bad_state"

    set bad to SimPs2Keyboard.keyboard_new_set(9)
    set closed to SimPs2Keyboard.keyboard_init(bad)
    expect closed.failed_closed to be yes
    expect SimPs2Keyboard.keyboard_gate_send(closed, 28).ok to be no
    expect SimPs2Keyboard.keyboard_gate_irq(closed).count to be 0
end

test "ps2-keyboard-irq: require_init and resync helpers enforce attestation and clear modifiers"
    import SimPs2Keyboard
    set raw to SimPs2Keyboard.keyboard_new()
    set req to SimPs2Keyboard.keyboard_require_init(raw)
    expect req.ok to be no
    expect req.reason to be "bad_state"

    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect SimPs2Keyboard.keyboard_require_init(kbd).ok to be yes
    set kbd.left_shift to yes
    set kbd.shift to yes
    set kbd.left_ctrl to yes
    set kbd.ctrl to yes
    set kbd.pressed to ["left_shift", "left_ctrl", "a"]
    set resynced to SimPs2Keyboard.keyboard_resync_modifiers(kbd)
    expect resynced.shift to be no
    expect resynced.ctrl to be no
    expect resynced.alt to be no
    expect length(SimPs2Keyboard.keyboard_pressed_keys(resynced)) to be 0
    expect resynced.resyncs > 0 to be yes

    set tampered to kbd
    set tampered.attest_token to 999999
    expect SimPs2Keyboard.keyboard_require_init(tampered).ok to be no
end

test "ps2-keyboard-irq: controller resync and attestation helpers handle bad/desynced state"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    expect SimPs2Keyboard.pk_controller_attested(ctrl) to be no
    set self to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_SELF_TEST)
    set ctrl to self.controller
    expect SimPs2Keyboard.pk_controller_attested(ctrl) to be yes

    set dirty to ctrl
    set dirty.out to [1, 2]
    set dirty.response_flags to [yes]
    set dirty.out_index to 5
    set dirty.bat_pending to yes
    set dirty.overrun to yes
    set dirty.irq_level to 1
    set dirty.inbuf to 1
    set sane to SimPs2Keyboard.pk_controller_sane(dirty)
    expect sane.out_index to be 0
    expect sane.inbuf to be 0

    set shaped to SimPs2Keyboard.controller_resync(sane)
    expect shaped.bat_pending to be no
    expect shaped.overrun to be no
    expect SimPs2Keyboard.controller_pending_output(shaped) to be 0
    expect SimPs2Keyboard.controller_irq_line(shaped) to be 0
    expect shaped.resyncs > 0 to be yes
    expect SimPs2Keyboard.pk_controller_shape("nope") to be no
    expect SimPs2Keyboard.pk_controller_shape(nothing) to be no
end

test "ps2-keyboard-irq: text/count sanitizers and typed helpers clamp malformed input"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_is_nan(nothing) to be no
    expect SimPs2Keyboard.pk_is_nan(1) to be no
    expect SimPs2Keyboard.pk_sat_add(10, 5) to be 15
    expect SimPs2Keyboard.pk_sat_add(9007199254740991, 5) to be 9007199254740991
    expect length(bytes_from_text("ab")) to be 2
    expect SimPs2Keyboard.pk_text_is_ascii("abc") to be yes
    expect SimPs2Keyboard.pk_cap_text_bytes("hello", 3) to be "hel"
    expect SimPs2Keyboard.pk_cap_text_bytes("hello", 0) to be ""

    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to "ok"
    set kbd.typed_chars to 9
    set kbd.typed_bytes to 9
    set kbd.typed_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(kbd)
    expect sane.typed to be "ok"
    expect sane.typed_chars to be 2
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be yes

    set appended to SimPs2Keyboard.pk_typed_append(sane, "!")
    expect appended.typed to be "ok!"
    expect appended.typed_chars to be 3
    expect appended.typed_bytes to be 3
end

test "ps2-keyboard-irq: low-level queue/modifier sanitizers handle malformed structures"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_list_has(["a", "b"], "b") to be yes
    expect SimPs2Keyboard.pk_list_has(["a", "b"], "z") to be no
    expect SimPs2Keyboard.pk_list_has(nothing, "a") to be no

    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pressed to ["a"]
    set marked to SimPs2Keyboard.pk_pressed_mark(kbd, "b", yes)
    expect length(marked.pressed) to be 2
    set unmarked to SimPs2Keyboard.pk_pressed_mark(marked, "a", no)
    expect SimPs2Keyboard.pk_list_has(unmarked.pressed, "a") to be no

    set dirty to SimPs2Keyboard.keyboard_new()
    set dirty.left_shift to yes
    set dirty.shift to yes
    set dirty.pressed to ["left_shift"]
    set core to SimPs2Keyboard.pk_resync_modifiers_core(dirty)
    expect core.shift to be no
    expect length(core.pressed) to be 0

    set lost to SimPs2Keyboard.pk_note_byte_loss(core, 2)
    expect lost.dropped to be 2
    expect lost.resyncs to be 1

    set q to SimPs2Keyboard.keyboard_new()
    set q.queue to ["a", 42, "c"]
    set q.queue_index to 1
    set q.dropped to 0
    set fixed to SimPs2Keyboard.pk_keyboard_queue_entries_sane(q)
    expect is_list(fixed.queue) to be yes
    expect fixed.queue to be ["a", "c"]
    expect fixed.dropped to be 1
    expect fixed.queue_index to be 1

    set k2 to SimPs2Keyboard.keyboard_new()
    set k2.set2_names to "bad"
    set k2.queue to "bad"
    set sane_core to SimPs2Keyboard.pk_keyboard_sane_core(k2)
    expect is_list(sane_core.queue) to be yes
    set sane_tables to SimPs2Keyboard.pk_keyboard_tables_sane(sane_core)
    expect is_list(sane_tables.set2_names) to be yes
    set sane_no_tables to SimPs2Keyboard.pk_keyboard_sane_no_tables(k2)
    expect sane_no_tables.kind to be "ps2-keyboard"
    set table to SimPs2Keyboard.pk_sane_name_table(["ok", 1, "toolongvaluexxxxxxxx"])
    expect table[0] to be "ok"
    expect table[1] to be ""
end


test "ps2-keyboard-irq: adversarial counters and cursors fail closed without overflow"
    import SimPs2Keyboard
    set huge to 1000000000000000000000000000000000000
    expect SimPs2Keyboard.pk_is_count(huge) to be no
    expect SimPs2Keyboard.pk_is_count(1.5) to be no
    expect SimPs2Keyboard.pk_is_count(-1) to be no
    expect SimPs2Keyboard.pk_is_count(nothing) to be no
    expect SimPs2Keyboard.pk_ensure_count(huge) to be 0
    expect SimPs2Keyboard.pk_is_nan(huge) to be no
    expect SimPs2Keyboard.pk_is_byte(huge) to be no
    expect SimPs2Keyboard.pk_is_byte(-1) to be no
    expect SimPs2Keyboard.pk_is_byte(1.5) to be no
    expect SimPs2Keyboard.pk_sat_add(huge, 5) to be PS2_MASK_CAP
    expect SimPs2Keyboard.pk_sat_add(5, huge) to be PS2_MASK_CAP
    expect SimPs2Keyboard.pk_sat_add(huge, huge) to be PS2_MASK_CAP
    expect SimPs2Keyboard.pk_sat_add(-5, 3) to be 3
    expect SimPs2Keyboard.pk_sat_add(1.5, 2.5) to be 3

    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b"]
    set kbd.queue_index to huge
    set c to SimPs2Keyboard.keyboard_read_char(kbd)
    expect c.ok to be no
    expect c.reason to be "empty"
    expect c.keyboard.queue_index <= length(c.keyboard.queue) to be yes
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to ["a", "b"]
    set kbd2.queue_index to -huge
    set c2 to SimPs2Keyboard.keyboard_read_char(kbd2)
    expect c2.ok to be yes
    expect c2.text to be "a"
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28]
    set ctrl.response_flags to [yes]
    set ctrl.out_index to huge
    expect SimPs2Keyboard.controller_pending_output(ctrl) to be 0
    expect SimPs2Keyboard.controller_has_output(ctrl) to be no
    set badbyte to SimPs2Keyboard.keyboard_decode(SimPs2Keyboard.keyboard_new(), huge)
    expect badbyte.ok to be no
    expect badbyte.reason to be "bad_byte"
    expect badbyte.keyboard.dropped to be 1
    set badrecv to SimPs2Keyboard.controller_receive(SimPs2Keyboard.controller_new(), huge)
    expect badrecv.ok to be no
    expect badrecv.reason to be "bad_byte"
    expect badrecv.controller.dropped to be 1
end

test "ps2-keyboard-irq: over-cap queue with malformed cursor is bounded and readable"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    repeat PS2_QUEUE_CAP + 3 times
        set q to push(q, "a")
    end
    set kbd.queue to q
    set kbd.queue_index to -99
    set c1 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect c1.ok to be yes
    expect c1.text to be "a"
    expect length(c1.keyboard.queue) to be PS2_QUEUE_CAP
    expect c1.keyboard.dropped to be 3
    expect c1.keyboard.queue_index to be 1
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to q
    set kbd2.queue_index to 999999
    set c2 to SimPs2Keyboard.keyboard_read_char(kbd2)
    expect c2.ok to be no
    expect c2.reason to be "empty"
    expect length(c2.keyboard.queue) to be 0
    expect c2.keyboard.queue_index to be 0
    expect c2.keyboard.dropped to be 3
end

test "ps2-keyboard-irq: desynced controller truncation clears both arrays and fails closed"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ten to []
    repeat 10 times
        set ten to push(ten, 28)
    end
    set ctrl.out to ten
    set ctrl.response_flags to []
    set sane to SimPs2Keyboard.pk_controller_sane(ctrl)
    expect length(sane.out) to be 0
    expect length(sane.response_flags) to be 0
    expect sane.overrun to be yes
    expect sane.dropped to be 10
    set read to SimPs2Keyboard.controller_read_data(sane)
    expect read.ok to be no
    expect read.reason to be "empty"
    expect length(read.controller.out) to be 0
    expect length(read.controller.response_flags) to be 0
    expect read.controller.overrun to be yes
end

test "ps2-keyboard-irq: noncanonical pause state is discarded instead of swallowing input"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pause_expected to [28, 90]
    set kbd.pause_seq to [28, 90]
    set kbd.pause_buffer to []
    set kbd.pause_remaining to 2
    set sane to SimPs2Keyboard.pk_pause_sane(kbd)
    expect sane.pause_remaining to be 0
    expect sane.pause_expected to be []
    expect sane.pause_buffer to be []
    expect sane.pause_seq to be []
    set bad to SimPs2Keyboard.keyboard_new()
    set bad.pause_expected to [119, 225, 240, 20, 240, 90]
    set bad.pause_seq to [20, 119, 225, 240, 20, 240, 119]
    set bad.pause_buffer to [20]
    set bad.pause_remaining to 6
    set tampered to SimPs2Keyboard.pk_pause_sane(bad)
    expect tampered.pause_remaining to be 0
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.keyboard.unknown to be 0
    expect decoded.keyboard.makes to be 1
    set ok1 to SimPs2Keyboard.keyboard_new_set(1)
    set ok1.pause_expected to [29, 69, 225, 157, 197]
    set ok1.pause_seq to [29, 69, 225, 157, 197]
    set ok1.pause_remaining to 5
    set kept1 to SimPs2Keyboard.pk_pause_sane(ok1)
    expect kept1.pause_remaining to be 5
    set ok2 to SimPs2Keyboard.keyboard_new_set(2)
    set ok2.pause_expected to [119, 225, 240, 20, 240, 119]
    set ok2.pause_seq to [20, 119, 225, 240, 20, 240, 119]
    set ok2.pause_buffer to [20]
    set ok2.pause_remaining to 6
    set kept2 to SimPs2Keyboard.pk_pause_sane(ok2)
    expect kept2.pause_remaining to be 6
end

test "ps2-keyboard-irq: disabled keyboard rejects pending set_leds data without acking"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.keyboard_enabled to no
    set ctrl.pending to "set_leds"
    set ctrl.inbuf to 1
    set before_acks to ctrl.acks
    set write to SimPs2Keyboard.controller_write_data(ctrl, 5)
    expect write.ok to be no
    expect write.reason to be "keyboard_disabled"
    expect write.controller.pending to be ""
    expect write.controller.inbuf to be 0
    expect write.controller.acks to be before_acks
    expect write.controller.dropped to be 1
    expect write.controller.keyboard_enabled to be no
end

test "ps2-keyboard-irq: text caps bound oversized inputs before allocation"
    import SimPs2Keyboard
    set huge to "x"
    repeat 17 times
        set huge to huge + huge
    end
    expect length(huge) > PS2_TYPED_CAP to be yes
    expect SimPs2Keyboard.pk_cap_text_bytes(huge, PS2_QUEUE_ENTRY_CAP) to be "xxxxxxxxxxxxxxxx"
    expect length(SimPs2Keyboard.pk_cap_text_bytes(huge, 7)) to be 7
    expect SimPs2Keyboard.pk_text_within_bytes(huge, 16) to be no
    expect SimPs2Keyboard.pk_text_within_bytes("abc", 3) to be yes
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to "x"
    set kbd.typed_chars to 1
    set kbd.typed_bytes to 1
    set kbd.typed_ascii to yes
    set appended to SimPs2Keyboard.pk_typed_append(kbd, huge)
    expect length(appended.typed) to be PS2_TYPED_CAP
    expect appended.typed_bytes to be PS2_TYPED_CAP
    expect appended.typed_chars to be PS2_TYPED_CAP
    set table to SimPs2Keyboard.pk_sane_name_table([huge, "ok"])
    expect length(table[0]) to be PS2_QUEUE_ENTRY_CAP
    expect table[1] to be "ok"
end
test "ps2-keyboard-irq: keyboard_deliver reports overrun once the inbox is saturated"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set first to SimPs2Keyboard.keyboard_deliver(kbd, 28)
    expect first.ok to be yes
    set cur to first.keyboard
    set prefilled to []
    set i to 1
    while i < PS2_KBD_INBOX_CAP
        set prefilled to push(prefilled, 50)
        set i to i + 1
    end
    set cur.inbox to prefilled
    expect length(cur.inbox) to be PS2_KBD_INBOX_CAP - 1
    set filled to SimPs2Keyboard.keyboard_deliver(cur, 50)
    expect filled.ok to be yes
    expect length(filled.keyboard.inbox) to be PS2_KBD_INBOX_CAP
    set cur to filled.keyboard
    set over to SimPs2Keyboard.keyboard_deliver(cur, 50)
    expect over.ok to be no
    expect over.reason to be "overrun"
    expect over.value to be 0
    expect over.keyboard.dropped to be 1
    expect over.keyboard.controller.dropped to be 1
    expect over.keyboard.controller.overrun to be yes
    expect over.keyboard.resyncs to be 1
    expect length(over.keyboard.inbox) to be PS2_KBD_INBOX_CAP
    expect length(over.keyboard.controller.out) to be 1
end
test "ps2-keyboard-irq: keyboard_stats neutralizes malformed queue entries and counts them as dropped"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", 5, {x: 1}, "b"]
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.queued to be 2
    expect stats.dropped to be 2
    expect stats.events to be 0
    set unreadable to SimPs2Keyboard.keyboard_new()
    set unreadable.queue to [nothing]
    set stats2 to SimPs2Keyboard.keyboard_stats(unreadable)
    expect stats2.queued to be 0
    expect stats2.dropped to be 1
end
test "ps2-keyboard-irq: keyboard_read_line marks a line truncated when a queue entry is malformed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", 7, "\n"]
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect line.text to be "a\n"
    expect line.truncated to be yes
    expect line.keyboard.dropped to be 1
    expect line.keyboard.reads to be 2
    expect length(line.keyboard.queue) to be 0
    expect line.keyboard.queue_index to be 0
end
test "ps2-keyboard-irq: controller_command rejects fractional and non-numeric commands"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set frac to SimPs2Keyboard.controller_command(ctrl, 170.5)
    expect frac.ok to be no
    expect frac.reason to be "bad_command"
    expect frac.response to be -1
    expect frac.controller.dropped to be 1
    expect frac.controller.commands to be 0
    set nil_cmd to SimPs2Keyboard.controller_command(frac.controller, nothing)
    expect nil_cmd.ok to be no
    expect nil_cmd.reason to be "bad_command"
    expect nil_cmd.controller.dropped to be 2
    expect nil_cmd.controller.commands to be 0
    set good to SimPs2Keyboard.controller_command(nil_cmd.controller, PS2_CMD_SELF_TEST)
    expect good.ok to be yes
    expect good.controller.commands to be 1
end
test "ps2-keyboard-irq: keyboard_clear_buffer accounts for undrained inbox bytes in dropped"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set first to SimPs2Keyboard.keyboard_deliver(kbd, 28)
    set second to SimPs2Keyboard.keyboard_deliver(first.keyboard, 50)
    set third to SimPs2Keyboard.keyboard_deliver(second.keyboard, 90)
    expect length(third.keyboard.inbox) to be 2
    set cleared to SimPs2Keyboard.keyboard_clear_buffer(third.keyboard)
    expect cleared.inbox to be []
    expect cleared.dropped to be 2
    expect SimPs2Keyboard.controller_pending_output(cleared.controller) to be 1
    set drained to SimPs2Keyboard.keyboard_irq(cleared)
    expect drained.text to be "a"
    expect drained.count to be 1
end
test "ps2-keyboard-irq: keyboard_machine_send_bytes rejects malformed payloads without touching IRQ counters"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    set bad to SimPs2Keyboard.keyboard_machine_send_bytes(machine, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_bytes"
    expect bad.dropped to be 1
    expect bad.machine.irqs to be 0
    expect bad.machine.handled to be 0
    expect length(bad.results) to be 0
    expect length(bad.sent) to be 0
    expect bad.keyboard.dropped to be 1
    set scalar to SimPs2Keyboard.keyboard_machine_send_bytes(bad.machine, 28)
    expect scalar.ok to be no
    expect scalar.reason to be "bad_bytes"
    expect scalar.machine.irqs to be 0
    expect scalar.keyboard.dropped to be 2
end
test "ps2-keyboard-irq: keyboard_name rejects out-of-range and non-numeric scancodes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    expect SimPs2Keyboard.keyboard_name(kbd, 128, no) to be ""
    expect SimPs2Keyboard.keyboard_name(kbd, 255, yes) to be ""
    expect SimPs2Keyboard.keyboard_name(kbd, -1, no) to be ""
    expect SimPs2Keyboard.keyboard_name(kbd, nothing, no) to be ""
    expect SimPs2Keyboard.keyboard_name(kbd, 28, no) to be "a"
    expect SimPs2Keyboard.keyboard_name(kbd, 107, yes) to be "left"
    expect SimPs2Keyboard.keyboard_name(nothing, 28, no) to be "a"
    set set1 to SimPs2Keyboard.keyboard_new_set(1)
    expect SimPs2Keyboard.keyboard_name(set1, 75, yes) to be "left"
    expect SimPs2Keyboard.keyboard_name(set1, 30, no) to be "a"
end

test "ps2-keyboard-irq: keyboard_read_char consumes one UTF-8 codepoint and preserves the remainder"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["éx", "\n"]
    set first to SimPs2Keyboard.keyboard_read_char(kbd)
    expect first.ok to be yes
    expect first.text to be "é"
    expect first.keyboard.queue_index to be 0
    expect first.keyboard.queue[0] to be "x"
    expect first.keyboard.reads to be 1
    set second to SimPs2Keyboard.keyboard_read_char(first.keyboard)
    expect second.ok to be yes
    expect second.text to be "x"
    expect second.keyboard.queue_index to be 0
    expect second.keyboard.reads to be 2
    set third to SimPs2Keyboard.keyboard_read_char(second.keyboard)
    expect third.ok to be yes
    expect third.text to be "\n"
    expect third.keyboard.reads to be 3
    set empty to SimPs2Keyboard.keyboard_read_char(third.keyboard)
    expect empty.ok to be no
    expect empty.reason to be "empty"
end
test "ps2-keyboard-irq: queue sanitization normalizes embedded newlines and control characters idempotently"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a\nb", "c\u0001d", "\u0001", "\t", "\n"]
    set clean to SimPs2Keyboard.pk_keyboard_queue_entries_sane(kbd)
    expect clean.queue to be ["a", "\n", "b", "cd", "", "\t", "\n"]
    expect clean.dropped to be 2
    expect clean.queue_index to be 0
    set again to SimPs2Keyboard.pk_keyboard_queue_entries_sane(clean)
    expect again.queue to be ["a", "\n", "b", "cd", "", "\t", "\n"]
    expect again.dropped to be 2
    set cursor_kbd to SimPs2Keyboard.keyboard_new()
    set cursor_kbd.queue to ["x\ny", "z"]
    set cursor_kbd.queue_index to 1
    set cursor_clean to SimPs2Keyboard.pk_keyboard_queue_entries_sane(cursor_kbd)
    expect cursor_clean.queue to be ["x", "\n", "y", "z"]
    expect cursor_clean.queue_index to be 3
    set next_line to SimPs2Keyboard.keyboard_read_char(cursor_clean)
    expect next_line.text to be "z"
end
test "ps2-keyboard-irq: typed byte and ascii metadata is derived from text bytes even on the decode fast path"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to "é"
    set kbd.typed_chars to 1
    set kbd.typed_bytes to 1
    set kbd.typed_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(kbd)
    expect sane.typed_chars to be 1
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be no
    set appended to SimPs2Keyboard.pk_typed_append(sane, "x")
    expect appended.typed to be "éx"
    expect appended.typed_chars to be 2
    expect appended.typed_bytes to be 3
    expect appended.typed_ascii to be no
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to "é"
    set forged.typed_chars to 1
    set forged.typed_bytes to 1
    set forged.typed_ascii to yes
    set decoded to SimPs2Keyboard.keyboard_decode(forged, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.typed to be "éa"
    expect decoded.keyboard.typed_chars to be 2
    expect decoded.keyboard.typed_bytes to be 3
    expect decoded.keyboard.typed_ascii to be no
end
test "ps2-keyboard-irq: auto-repeat makes do not retoggle lock keys"
    import SimPs2Keyboard
    set caps_kbd to SimPs2Keyboard.keyboard_new()
    set caps_rep to SimPs2Keyboard.keyboard_send_bytes(caps_kbd, [88, 88, 28])
    set caps_ev to SimPs2Keyboard.keyboard_irq(caps_rep.keyboard)
    expect caps_ev.keyboard.caps to be yes
    expect caps_ev.text to be "A"
    set caps_off to SimPs2Keyboard.keyboard_send_bytes(caps_ev.keyboard, [240, 88, 88, 28])
    set caps_off_ev to SimPs2Keyboard.keyboard_irq(caps_off.keyboard)
    expect caps_off_ev.keyboard.caps to be no
    expect caps_off_ev.text to be "a"
    set num_kbd to SimPs2Keyboard.keyboard_new()
    set num_rep to SimPs2Keyboard.keyboard_send_bytes(num_kbd, [119, 119])
    set num_ev to SimPs2Keyboard.keyboard_irq(num_rep.keyboard)
    expect num_ev.keyboard.num to be yes
    set num_off to SimPs2Keyboard.keyboard_send_bytes(num_ev.keyboard, [240, 119, 119])
    set num_off_ev to SimPs2Keyboard.keyboard_irq(num_off.keyboard)
    expect num_off_ev.keyboard.num to be no
    set scroll_kbd to SimPs2Keyboard.keyboard_new()
    set scroll_rep to SimPs2Keyboard.keyboard_send_bytes(scroll_kbd, [126, 126])
    set scroll_ev to SimPs2Keyboard.keyboard_irq(scroll_rep.keyboard)
    expect scroll_ev.keyboard.scroll to be yes
end
test "ps2-keyboard-irq: byte loss resynchronizes parser prefixes on every decode path"
    import SimPs2Keyboard
    set ext_kbd to SimPs2Keyboard.keyboard_new()
    set ext to SimPs2Keyboard.keyboard_decode(ext_kbd, PS2_PREFIX_EXTENDED)
    expect ext.keyboard.extended to be yes
    set ext_lost to SimPs2Keyboard.keyboard_decode(ext.keyboard, 999)
    expect ext_lost.ok to be no
    expect ext_lost.reason to be "bad_byte"
    expect ext_lost.keyboard.extended to be no
    expect ext_lost.keyboard.break_pending to be no
    expect ext_lost.keyboard.dropped to be 1
    set brk_kbd to SimPs2Keyboard.keyboard_new()
    set brk to SimPs2Keyboard.keyboard_decode(brk_kbd, PS2_PREFIX_BREAK_SET2)
    expect brk.keyboard.break_pending to be yes
    set brk_lost to SimPs2Keyboard.keyboard_decode(brk.keyboard, 999)
    expect brk_lost.keyboard.break_pending to be no
    set pause_kbd to SimPs2Keyboard.keyboard_new()
    set paused to SimPs2Keyboard.keyboard_decode(pause_kbd, PS2_PREFIX_PAUSE)
    expect paused.keyboard.pause_remaining to be 7
    set pause_lost to SimPs2Keyboard.keyboard_decode(paused.keyboard, 999)
    expect pause_lost.keyboard.pause_remaining to be 0
    expect pause_lost.keyboard.pause_expected to be []
    expect pause_lost.keyboard.pause_buffer to be []
    set inbox_kbd to SimPs2Keyboard.keyboard_new()
    set inbox_kbd.extended to yes
    set inbox_kbd.break_pending to yes
    set big_inbox to []
    repeat PS2_KBD_INBOX_CAP + 2 times
        set big_inbox to push(big_inbox, 28)
    end
    set inbox_kbd.inbox to big_inbox
    set inbox_decoded to SimPs2Keyboard.keyboard_decode(inbox_kbd, 28)
    expect inbox_decoded.keyboard.extended to be no
    expect inbox_decoded.keyboard.break_pending to be no
    expect inbox_decoded.keyboard.dropped to be 2
end
test "ps2-keyboard-irq: repeated keyboard_stats on malformed queues is idempotent"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", 5, "b\nc", "\u0001"]
    set first to SimPs2Keyboard.keyboard_stats(kbd)
    expect first.queued to be 5
    expect first.dropped to be 2
    set second to SimPs2Keyboard.keyboard_stats(kbd)
    expect second.queued to be 5
    expect second.dropped to be 2
    set third to SimPs2Keyboard.keyboard_stats(kbd)
    expect third.queued to be 5
    expect third.dropped to be 2
end
test "ps2-keyboard-irq: index clamping rejects fractional negative and oversized cursors"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_clamped_index(1.5, 10) to be 0
    expect SimPs2Keyboard.pk_clamped_index(-3, 10) to be 0
    expect SimPs2Keyboard.pk_clamped_index("7", 10) to be 0
    expect SimPs2Keyboard.pk_clamped_index(nothing, 5) to be 0
    expect SimPs2Keyboard.pk_clamped_index(99, 10) to be 10
    expect SimPs2Keyboard.pk_clamped_index(3, 10) to be 3
    expect SimPs2Keyboard.pk_clamped_index(10, 10) to be 10
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b"]
    set kbd.queue_index to 99
    set drained to SimPs2Keyboard.keyboard_read_char(kbd)
    expect drained.ok to be no
    expect drained.reason to be "empty"
    expect drained.keyboard.queue_index to be 0
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to ["a", "b"]
    set kbd2.queue_index to 1.5
    set first to SimPs2Keyboard.keyboard_read_char(kbd2)
    expect first.ok to be yes
    expect first.text to be "a"
    expect first.keyboard.queue to be ["b"]
    expect first.keyboard.queue_index to be 0
end
test "ps2-keyboard-irq: irq drain clears stale pending config on disabled and closed keyboards"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disabled to SimPs2Keyboard.controller_command(kbd.controller, PS2_CMD_DISABLE_KBD)
    set ctrl to disabled.controller
    set ctrl.pending to "write_config"
    set ctrl.inbuf to 1
    set kbd.controller to ctrl
    set drained to SimPs2Keyboard.keyboard_irq(kbd)
    expect drained.ok to be no
    expect drained.reason to be "keyboard_disabled"
    expect drained.keyboard.controller.pending to be ""
    expect drained.keyboard.controller.inbuf to be 0
    expect drained.keyboard.controller.last_was_command to be no
    set reenabled to SimPs2Keyboard.keyboard_irq(drained.keyboard)
    expect reenabled.ok to be no
    expect reenabled.reason to be "keyboard_disabled"
    expect reenabled.keyboard.controller.pending to be ""
    set closed_kbd to SimPs2Keyboard.keyboard_new()
    set closed_ctrl to closed_kbd.controller
    set closed_ctrl.pending to "write_config"
    set closed_ctrl.inbuf to 1
    set closed_kbd.controller to closed_ctrl
    set closed_kbd.failed_closed to yes
    set closed_drain to SimPs2Keyboard.keyboard_irq(closed_kbd)
    expect closed_drain.ok to be no
    expect closed_drain.reason to be "fail_closed"
    expect closed_drain.keyboard.controller.pending to be ""
    expect closed_drain.keyboard.controller.inbuf to be 0
    expect closed_drain.keyboard.controller.last_was_command to be no
    set bad_base to SimPs2Keyboard.keyboard_new()
    set bad_ctrl to bad_base.controller
    set bad_ctrl.bad_state to yes
    set bad_ctrl.pending to "write_config"
    set bad_ctrl.inbuf to 1
    set bad_kbd to SimPs2Keyboard.keyboard_new()
    set bad_kbd.controller to bad_ctrl
    set bad_drain to SimPs2Keyboard.keyboard_irq(bad_kbd)
    expect bad_drain.ok to be no
    expect bad_drain.reason to be "bad_controller_state"
    expect bad_drain.keyboard.controller.pending to be ""
    expect bad_drain.keyboard.controller.inbuf to be 0
    expect bad_drain.keyboard.controller.last_was_command to be no
end
test "ps2-keyboard-irq: failed controller command push does not advance command stats"
    import SimPs2Keyboard
    set base to SimPs2Keyboard.controller_new()
    set occupied to SimPs2Keyboard.controller_receive(base, 28)
    set before to occupied.controller
    set cmd to SimPs2Keyboard.controller_command(before, PS2_CMD_READ_CONFIG)
    expect cmd.ok to be no
    expect cmd.reason to be "overrun"
    expect cmd.controller.commands to be before.commands
    expect cmd.controller.last_command to be before.last_command
    expect cmd.controller.last_was_command to be before.last_was_command
    set occupied2 to SimPs2Keyboard.controller_receive(SimPs2Keyboard.controller_new(), 29)
    set self_cmd to SimPs2Keyboard.controller_command(occupied2.controller, PS2_CMD_SELF_TEST)
    expect self_cmd.ok to be no
    expect self_cmd.controller.commands to be 0
    expect self_cmd.controller.self_test_ok to be no
    expect self_cmd.controller.self_test_token to be 0
    expect self_cmd.controller.last_was_command to be no
    set unsupported to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_WRITE_KBD_IN)
    expect unsupported.ok to be no
    expect unsupported.controller.commands to be 0
    expect unsupported.controller.last_command to be 0
    expect unsupported.controller.last_was_command to be no
    set unknown_cmd to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), 99)
    expect unknown_cmd.ok to be no
    expect unknown_cmd.controller.commands to be 0
    expect unknown_cmd.controller.last_was_command to be no
    set good to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST)
    expect good.ok to be yes
    expect good.controller.commands to be 1
    expect good.controller.last_command to be PS2_CMD_SELF_TEST
    expect good.controller.last_was_command to be yes
end
test "ps2-keyboard-irq: tampered typed_verified cache is rejected and recomputed"
    import SimPs2Keyboard
    set huge to SimPs2Keyboard.keyboard_new()
    set huge.typed to "abc"
    set huge.typed_chars to 3
    set huge.typed_bytes to 3
    set huge.typed_ascii to yes
    set huge.typed_verified to "abc"
    set huge.typed_verified_bytes to 65536
    set huge.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(huge)
    expect sane.typed_bytes to be 3
    expect sane.typed_ascii to be yes
    expect sane.typed_verified_bytes to be 3
    expect sane.typed_verified_ascii to be yes
    set multibyte to SimPs2Keyboard.keyboard_new()
    set multibyte.typed to "é"
    set multibyte.typed_chars to 1
    set multibyte.typed_bytes to 2
    set multibyte.typed_ascii to no
    set multibyte.typed_verified to "é"
    set multibyte.typed_verified_bytes to 1
    set multibyte.typed_verified_ascii to yes
    set fixed to SimPs2Keyboard.pk_typed_sane(multibyte)
    expect fixed.typed_bytes to be 2
    expect fixed.typed_ascii to be no
    expect fixed.typed_verified_bytes to be 2
    expect fixed.typed_verified_ascii to be no
    set wrong_ascii to SimPs2Keyboard.keyboard_new()
    set wrong_ascii.typed to "abc"
    set wrong_ascii.typed_chars to 3
    set wrong_ascii.typed_bytes to 3
    set wrong_ascii.typed_ascii to yes
    set wrong_ascii.typed_verified to "abc"
    set wrong_ascii.typed_verified_bytes to 3
    set wrong_ascii.typed_verified_ascii to no
    set ascii_fixed to SimPs2Keyboard.pk_typed_sane(wrong_ascii)
    expect ascii_fixed.typed_bytes to be 3
    expect ascii_fixed.typed_ascii to be yes
    expect ascii_fixed.typed_verified_ascii to be yes
    set decoded to SimPs2Keyboard.keyboard_decode(multibyte, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.typed to be "éa"
    expect decoded.keyboard.typed_chars to be 2
    expect decoded.keyboard.typed_bytes to be 3
    expect decoded.keyboard.typed_ascii to be no
    expect decoded.keyboard.typed_verified_bytes to be 3
    expect decoded.keyboard.typed_verified_ascii to be no
end
test "ps2-keyboard-irq: malformed pressed containers are sanitized on reads stats and decode"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.pressed to ["a", nothing, 7, "a", "", "bad\nkey", "\u0001", "left_shift"]
    set pressed to SimPs2Keyboard.keyboard_pressed_keys(kbd)
    expect pressed to be ["a", "left_shift"]
    set once to SimPs2Keyboard.keyboard_pressed_keys(kbd)
    expect once to be ["a", "left_shift"]
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.pressed to be 2
    expect stats.dropped to be 6
    set tampered to SimPs2Keyboard.keyboard_new()
    set tampered.pressed to ["a", 5, "left_shift"]
    set decoded to SimPs2Keyboard.keyboard_decode(tampered, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.pressed to be ["a", "left_shift"]
    expect decoded.keyboard.dropped to be 1
    set malformed to SimPs2Keyboard.keyboard_new()
    set malformed.pressed to "not-a-list"
    set fixed to SimPs2Keyboard.keyboard_pressed_keys(malformed)
    expect fixed to be []
    expect SimPs2Keyboard.keyboard_stats(malformed).dropped to be 1
end
test "ps2-keyboard-irq: read_char scrubs embedded newlines and control bytes per entry"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a\nb", "c\u0001d", "\u0001", "\t", "\n", "e\u007ff", "g\u0080h"]
    set r1 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect r1.ok to be yes
    expect r1.text to be "a"
    expect r1.keyboard.dropped to be 0
    set r2 to SimPs2Keyboard.keyboard_read_char(r1.keyboard)
    expect r2.ok to be yes
    expect r2.text to be "\n"
    set r3 to SimPs2Keyboard.keyboard_read_char(r2.keyboard)
    expect r3.text to be "b"
    set r4 to SimPs2Keyboard.keyboard_read_char(r3.keyboard)
    expect r4.text to be "c"
    expect r4.keyboard.dropped to be 1
    set r5 to SimPs2Keyboard.keyboard_read_char(r4.keyboard)
    expect r5.text to be "d"
    set r6 to SimPs2Keyboard.keyboard_read_char(r5.keyboard)
    expect r6.ok to be no
    expect r6.reason to be "empty_entry"
    expect r6.keyboard.dropped to be 2
    set r7 to SimPs2Keyboard.keyboard_read_char(r6.keyboard)
    expect r7.ok to be yes
    expect r7.text to be "\t"
    set r8 to SimPs2Keyboard.keyboard_read_char(r7.keyboard)
    expect r8.text to be "\n"
    set r9 to SimPs2Keyboard.keyboard_read_char(r8.keyboard)
    expect r9.text to be "e"
    expect r9.keyboard.dropped to be 3
    set r10 to SimPs2Keyboard.keyboard_read_char(r9.keyboard)
    expect r10.text to be "f"
    set r11 to SimPs2Keyboard.keyboard_read_char(r10.keyboard)
    expect r11.text to be "g"
    expect r11.keyboard.dropped to be 4
    set r12 to SimPs2Keyboard.keyboard_read_char(r11.keyboard)
    expect r12.text to be "h"
    expect SimPs2Keyboard.keyboard_read_char(r12.keyboard).reason to be "empty"
end
test "ps2-keyboard-irq: read_line scrubs embedded newlines and control bytes across entries"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "\u0001b", "c\n", "\n"]
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect line.text to be "abc\n"
    expect line.truncated to be yes
    expect line.keyboard.dropped to be 1
    expect line.keyboard.reads to be 4
    expect length(line.keyboard.queue) to be 1
    expect line.keyboard.queue[0] to be "\n"
    set embedded to SimPs2Keyboard.keyboard_new()
    set embedded.queue to ["ab\ncd"]
    set cut to SimPs2Keyboard.keyboard_read_line(embedded)
    expect cut.ok to be yes
    expect cut.text to be "ab\n"
    expect cut.truncated to be no
    expect cut.keyboard.dropped to be 0
    expect cut.keyboard.reads to be 2
    expect length(cut.keyboard.queue) to be 1
    expect cut.keyboard.queue[0] to be "cd"
    set only_ctl to SimPs2Keyboard.keyboard_new()
    set only_ctl.queue to ["x", "\u0001", "\n"]
    set scrubbed to SimPs2Keyboard.keyboard_read_line(only_ctl)
    expect scrubbed.ok to be yes
    expect scrubbed.text to be "x\n"
    expect scrubbed.truncated to be yes
    expect scrubbed.keyboard.dropped to be 1
    set partial_kbd to SimPs2Keyboard.keyboard_new()
    set partial_kbd.queue to ["a\u0001b", "c"]
    set partial to SimPs2Keyboard.keyboard_read_line(partial_kbd)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    expect partial.keyboard.dropped to be 1
    expect partial.keyboard.queue to be ["ab", "c"]
end
test "ps2-keyboard-irq: desynced controller state latches fail_closed and clears output"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set ctrl to kbd.controller
    set ctrl.out to [28, 29]
    set ctrl.response_flags to []
    set ctrl.out_index to 0
    set kbd.controller to ctrl
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_controller_state"
    expect decoded.keyboard.failed_closed to be yes
    expect length(decoded.keyboard.queue) to be 0
    expect length(decoded.keyboard.controller.out) to be 0
    expect length(decoded.keyboard.controller.response_flags) to be 0
    expect decoded.keyboard.controller.out_index to be 0
    expect decoded.keyboard.controller.dropped >= 2 to be yes
    expect decoded.keyboard.dropped >= 1 to be yes
    set retry to SimPs2Keyboard.keyboard_decode(decoded.keyboard, 28)
    expect retry.ok to be no
    expect retry.reason to be "fail_closed"
    expect retry.keyboard.failed_closed to be yes
    set bad_ctrl to SimPs2Keyboard.controller_new()
    set bad_ctrl.out to [28]
    set bad_ctrl.response_flags to []
    set bad_ctrl.bad_state to yes
    set bad_kbd to SimPs2Keyboard.keyboard_new()
    set bad_kbd.controller to bad_ctrl
    set recovered to SimPs2Keyboard.keyboard_decode(bad_kbd, 28)
    expect recovered.ok to be no
    expect recovered.reason to be "bad_controller_state"
    expect recovered.keyboard.bad_state to be yes
    expect recovered.keyboard.dropped >= 1 to be yes
    set half to SimPs2Keyboard.keyboard_new()
    set half_ctrl to half.controller
    set half_ctrl.out_index to 99
    set half.controller to half_ctrl
    set half_decoded to SimPs2Keyboard.keyboard_decode(half, 28)
    expect half_decoded.ok to be yes
    expect half_decoded.keyboard.queue[0] to be "a"
    expect half_decoded.keyboard.controller.out_index to be 0
end
test "ps2-keyboard-irq: large queue machine wrapper drain stays bounded and linear"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    set big to []
    repeat 64 times
        set big to push(big, "x")
    end
    set machine_kbd to machine.keyboard
    set machine_kbd.queue to big
    set machine.keyboard to machine_kbd
    set got to 0
    set all_x to yes
    while got < 64
        set ch to SimPs2Keyboard.keyboard_machine_read_char(machine)
        if ch.ok is no or ch.text is not "x" then
            set all_x to no
        end
        set machine to ch.machine
        set got to got + 1
    end
    expect all_x to be yes
    expect machine.keyboard.reads to be 64
    expect length(machine.keyboard.queue) to be 0
    expect machine.keyboard.queue_index to be 0
    expect SimPs2Keyboard.keyboard_machine_read_char(machine).reason to be "empty"
    set line_machine to SimPs2Keyboard.keyboard_machine_new()
    set lq to []
    repeat 64 times
        set lq to push(lq, "a")
    end
    set lq to push(lq, "\n")
    set line_kbd to line_machine.keyboard
    set line_kbd.queue to lq
    set line_machine.keyboard to line_kbd
    set line to SimPs2Keyboard.keyboard_machine_read_line(line_machine)
    expect line.ok to be yes
    expect length(line.text) to be 65
    expect line.machine.keyboard.reads to be 65
    expect length(line.machine.keyboard.queue) to be 0
    expect length(line.machine.keyboard.queue) <= PS2_QUEUE_CAP to be yes
end
test "ps2-keyboard-irq: forged multibyte typed metadata cannot bypass byte or ascii checks"
    import SimPs2Keyboard
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to "é"
    set forged.typed_chars to 1
    set forged.typed_bytes to 1
    set forged.typed_ascii to yes
    set forged.typed_verified to "é"
    set forged.typed_verified_bytes to 1
    set forged.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(forged)
    expect sane.typed_chars to be 1
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be no
    expect sane.typed_verified_bytes to be 2
    expect sane.typed_verified_ascii to be no
    set decoded to SimPs2Keyboard.keyboard_decode(forged, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.typed to be "éa"
    expect decoded.keyboard.typed_chars to be 2
    expect decoded.keyboard.typed_bytes to be 3
    expect decoded.keyboard.typed_ascii to be no
    set appended to SimPs2Keyboard.pk_typed_append(forged, "a")
    expect appended.typed to be "éa"
    expect appended.typed_bytes to be 3
    expect appended.typed_ascii to be no
    set warm to SimPs2Keyboard.keyboard_decode(SimPs2Keyboard.keyboard_new(), 28).keyboard
    expect warm.typed to be "a"
    set warm.typed to "é"
    set warm.typed_chars to 1
    set warm.typed_bytes to 1
    set warm.typed_ascii to yes
    set warm.typed_verified to "é"
    set warm.typed_verified_bytes to 1
    set warm.typed_verified_ascii to yes
    set rewarmed to SimPs2Keyboard.keyboard_decode(warm, 28)
    expect rewarmed.ok to be yes
    expect rewarmed.keyboard.typed to be "éa"
    expect rewarmed.keyboard.typed_chars to be 2
    expect rewarmed.keyboard.typed_bytes to be 3
    expect rewarmed.keyboard.typed_ascii to be no

    set big to "é"
    repeat 12 times
        set big to big + big
    end
    set big to big + "é"
    expect length(big) to be PS2_QUEUE_CAP + 1
    set huge to SimPs2Keyboard.keyboard_new()
    set huge.typed to big
    set huge.typed_chars to PS2_QUEUE_CAP + 1
    set huge.typed_bytes to PS2_QUEUE_CAP + 1
    set huge.typed_ascii to yes
    set huge.typed_verified to big
    set huge.typed_verified_bytes to PS2_QUEUE_CAP + 1
    set huge.typed_verified_ascii to yes
    set huge_len to PS2_QUEUE_CAP + 1
    set huge_bytes to huge_len * 2
    set huge_sane to SimPs2Keyboard.pk_typed_sane(huge)
    expect huge_sane.typed_chars to be huge_len
    expect huge_sane.typed_bytes to be huge_bytes
    expect huge_sane.typed_ascii to be no
    expect huge_sane.typed_verified_bytes to be huge_bytes
    expect huge_sane.typed_verified_ascii to be no
    set huge_decoded to SimPs2Keyboard.keyboard_decode(huge, 28)
    expect huge_decoded.ok to be yes
    expect huge_decoded.keyboard.typed_chars to be huge_len + 1
    expect huge_decoded.keyboard.typed_bytes to be huge_bytes + 1
    expect huge_decoded.keyboard.typed_ascii to be no
end
test "ps2-keyboard-irq: unicode typed append enforces the byte cap without splitting codepoints"
    import SimPs2Keyboard
    set uni to "é"
    repeat 15 times
        set uni to uni + uni
    end
    expect length(uni) to be 32768
    expect length(bytes_from_text(uni)) to be PS2_TYPED_CAP
    set near_kbd to SimPs2Keyboard.keyboard_new()
    set near_typed to text.slice(uni, 0, 32767)
    set near_kbd.typed to near_typed
    set near_kbd.typed_chars to 32767
    set near_kbd.typed_bytes to PS2_TYPED_CAP - 2
    set near_kbd.typed_ascii to no
    set near_kbd.typed_verified to near_typed
    set near_kbd.typed_verified_bytes to PS2_TYPED_CAP - 2
    set near_kbd.typed_verified_ascii to no
    set appended_near to SimPs2Keyboard.pk_typed_append(near_kbd, "éx")
    expect appended_near.typed to be uni
    expect appended_near.typed_chars to be 32768
    expect appended_near.typed_bytes to be PS2_TYPED_CAP
    expect appended_near.typed_ascii to be no
    expect length(bytes_from_text(appended_near.typed)) to be PS2_TYPED_CAP
end
test "ps2-keyboard-irq: keyboard_init fails closed on corrupt controller state"
    import SimPs2Keyboard
    set base to SimPs2Keyboard.keyboard_new()
    set bad_ctrl to base.controller
    set bad_ctrl.bad_state to yes
    set base.controller to bad_ctrl
    set failed to SimPs2Keyboard.keyboard_init(base)
    expect failed.init to be no
    expect failed.init_reason to be "bad_controller_state"
    expect failed.failed_closed to be yes
    expect failed.bad_state to be yes
    expect failed.controller.bad_state to be yes
    expect failed.controller.irq_enabled to be no
    expect failed.controller.keyboard_enabled to be no
    expect failed.self_test to be no
    expect failed.interface_ok to be no
    expect SimPs2Keyboard.keyboard_stats(failed).bad_state to be yes
    expect SimPs2Keyboard.keyboard_require_init(failed).ok to be no
    expect SimPs2Keyboard.keyboard_gate_send(failed, 28).reason to be "bad_state"
    set malformed to SimPs2Keyboard.keyboard_new()
    set malformed.controller to {kind: "not-i8042"}
    set malformed_failed to SimPs2Keyboard.keyboard_init(malformed)
    expect malformed_failed.init to be no
    expect malformed_failed.init_reason to be "bad_controller_state"
    expect malformed_failed.failed_closed to be yes
    expect malformed_failed.bad_state to be yes
    expect malformed_failed.controller.bad_state to be yes
    expect malformed_failed.controller.keyboard_enabled to be no
end
test "ps2-keyboard-irq: bad_state rejects decode deliver and byte-send paths"
    import SimPs2Keyboard
    set dec_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set dec_kbd.bad_state to yes
    set decoded to SimPs2Keyboard.keyboard_decode(dec_kbd, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_state"
    expect decoded.event to be nothing
    expect decoded.text to be ""
    expect decoded.keyboard.bad_state to be yes
    expect decoded.keyboard.dropped >= 1 to be yes
    set del_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set del_kbd.bad_state to yes
    set delivered to SimPs2Keyboard.keyboard_deliver(del_kbd, 28)
    expect delivered.ok to be no
    expect delivered.reason to be "bad_state"
    expect delivered.value to be 0
    expect delivered.keyboard.bad_state to be yes
    expect delivered.keyboard.dropped >= 1 to be yes
    set send_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set send_kbd.bad_state to yes
    set sent to SimPs2Keyboard.keyboard_send_bytes(send_kbd, [28, 50])
    expect sent.ok to be no
    expect sent.reason to be "dropped"
    expect length(sent.sent) to be 0
    expect length(sent.results) to be 2
    expect sent.results[0].reason to be "bad_state"
    expect sent.results[1].reason to be "bad_state"
    set bad_ctrl to SimPs2Keyboard.controller_new()
    set bad_ctrl.bad_state to yes
    set ctrl_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl_kbd.controller to bad_ctrl
    set ctrl_deliver to SimPs2Keyboard.keyboard_deliver(ctrl_kbd, 28)
    expect ctrl_deliver.ok to be no
    expect ctrl_deliver.reason to be "bad_controller_state"
    expect ctrl_deliver.keyboard.bad_state to be yes
    expect ctrl_deliver.keyboard.dropped >= 1 to be yes
    set ctrl2 to SimPs2Keyboard.controller_new()
    set ctrl2.bad_state to yes
    set ctrl_dec_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl_dec_kbd.controller to ctrl2
    set ctrl_decoded to SimPs2Keyboard.keyboard_decode(ctrl_dec_kbd, 28)
    expect ctrl_decoded.ok to be no
    expect ctrl_decoded.reason to be "bad_controller_state"
    expect ctrl_decoded.keyboard.bad_state to be yes
end
test "ps2-keyboard-irq: keyboard_stats is side-effect free on malformed caller state"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", 5, "b\nc", "\u0001"]
    set kbd.queue_index to 99
    set kbd.dropped to 0
    set kbd.pressed to ["a", 5, "a"]
    set first to SimPs2Keyboard.keyboard_stats(kbd)
    expect first.queued to be 0
    expect first.dropped to be 4
    expect kbd.queue to be ["a", 5, "b\nc", "\u0001"]
    expect kbd.queue_index to be 99
    expect kbd.dropped to be 0
    expect kbd.pressed to be ["a", 5, "a"]
    set second to SimPs2Keyboard.keyboard_stats(kbd)
    expect second.queued to be 0
    expect second.dropped to be 4
    expect kbd.queue to be ["a", 5, "b\nc", "\u0001"]
    expect kbd.queue_index to be 99
    expect kbd.dropped to be 0
    expect kbd.pressed to be ["a", 5, "a"]
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 999]
    set ctrl.response_flags to [no, no]
    set ctrl.out_index to 1
    set ctrl_kbd to SimPs2Keyboard.keyboard_new()
    set ctrl_kbd.controller to ctrl
    set ctrl_stats to SimPs2Keyboard.keyboard_stats(ctrl_kbd)
    expect ctrl_stats.pending to be 0
    expect ctrl_kbd.controller.out to be [28, 999]
    expect ctrl_kbd.controller.dropped to be 0
    expect ctrl_kbd.controller.out_index to be 1
    set over_q to []
    repeat 20 times
        set over_q to push(over_q, "x")
    end
    set over_kbd to SimPs2Keyboard.keyboard_new()
    set over_kbd.queue to over_q
    set over_kbd.queue_index to 3
    set over_kbd.dropped to 0
    set over_stats to SimPs2Keyboard.keyboard_stats(over_kbd)
    expect over_stats.queued to be 17
    expect over_kbd.dropped to be 0
    expect length(over_kbd.queue) to be 20
    expect over_kbd.queue_index to be 3
end
test "ps2-keyboard-irq: queue admission reclaims consumed prefix and preserves FIFO at cap"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    repeat PS2_QUEUE_CAP times
        set q to push(q, "old")
    end
    set kbd.queue to q
    set kbd.queue_index to 5
    set kbd.dropped to 0
    set adm to SimPs2Keyboard.pk_queue_admit(kbd, "next\nline")
    expect adm.ok to be yes
    expect adm.evicted to be no
    expect adm.keyboard.queue_index to be 0
    expect length(adm.keyboard.queue) to be PS2_QUEUE_CAP - 5 + 3
    expect adm.keyboard.queue[0] to be "old"
    expect adm.keyboard.queue[PS2_QUEUE_CAP - 6] to be "old"
    expect adm.keyboard.queue[PS2_QUEUE_CAP - 5] to be "next"
    expect adm.keyboard.queue[PS2_QUEUE_CAP - 4] to be "\n"
    expect adm.keyboard.queue[PS2_QUEUE_CAP - 3] to be "line"
    expect adm.keyboard.dropped to be 0
    expect adm.keyboard.overflow to be 0
    set evict_kbd to SimPs2Keyboard.keyboard_new()
    set evict_q to []
    repeat PS2_QUEUE_CAP times
        set evict_q to push(evict_q, "tail")
    end
    set evict_kbd.queue to evict_q
    set evict_kbd.queue_index to 4
    set evict_kbd.dropped to 0
    set evict_kbd.overflow to 0
    set evict to SimPs2Keyboard.pk_queue_admit(evict_kbd, "\n\n\n\n\n\n")
    expect evict.ok to be yes
    expect evict.evicted to be no
    expect evict.overflowed to be yes
    expect evict.reason to be "overflow"
    expect evict.keyboard.queue_index to be 0
    expect length(evict.keyboard.queue) to be PS2_QUEUE_CAP
    expect evict.keyboard.queue[0] to be "tail"
    expect evict.keyboard.queue[PS2_QUEUE_CAP - 5] to be "tail"
    expect evict.keyboard.queue[PS2_QUEUE_CAP - 4] to be "\n"
    expect evict.keyboard.queue[PS2_QUEUE_CAP - 1] to be "\n"
    expect evict.keyboard.dropped to be 2
    expect evict.keyboard.overflow to be 2
end
test "ps2-keyboard-irq: gate wrappers reject disabled closed unattested and bad-state keyboards"
    import SimPs2Keyboard
    set base to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set disable_cmd to SimPs2Keyboard.controller_command(base.controller, PS2_CMD_DISABLE_KBD)
    set disabled to base
    set disabled.controller to disable_cmd.controller
    expect SimPs2Keyboard.keyboard_gate_send(disabled, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_send_bytes(disabled, [28]).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_irq(disabled).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_read_char(disabled).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_read_line(disabled).reason to be "bad_state"
    set unattested to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set unattested.attested to no
    expect SimPs2Keyboard.keyboard_require_init(unattested).ok to be no
    expect SimPs2Keyboard.keyboard_gate_send(unattested, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_irq(unattested).reason to be "bad_state"
    set closed to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set closed.failed_closed to yes
    expect SimPs2Keyboard.keyboard_gate_send_bytes(closed, [28]).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_read_char(closed).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_read_line(closed).reason to be "bad_state"
    set bad_token to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_token.attest_token to 7
    expect SimPs2Keyboard.keyboard_gate_send(bad_token, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_irq(bad_token).reason to be "bad_state"
    set bad_state_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_state_kbd.bad_state to yes
    expect SimPs2Keyboard.keyboard_gate_send(bad_state_kbd, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_gate_irq(bad_state_kbd).reason to be "bad_state"
end

test "ps2-keyboard-irq: unicode format and bidi controls are rejected in queue entries and name tables"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u061c") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u200b") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u200d") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u200e") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u200f") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u202e") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u2060") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u2066") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\ufeff") to be yes
    expect SimPs2Keyboard.pk_queue_entry_clean("safe") to be yes
    expect SimPs2Keyboard.pk_queue_entry_clean("a\u200bb") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("a\u202eb") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("\ufeffa") to be no
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a\u200bb", "c\u2066d", "safe"]
    set ch to SimPs2Keyboard.keyboard_read_char(kbd)
    expect ch.ok to be yes
    expect ch.text to be "a"
    expect ch.keyboard.queue[0] to be "b"
    expect ch.keyboard.dropped >= 1 to be yes
    set kbd_line to SimPs2Keyboard.keyboard_new()
    set kbd_line.queue to ["x\u200ey\nz"]
    set line to SimPs2Keyboard.keyboard_read_line(kbd_line)
    expect line.ok to be yes
    expect line.text to be "xy\n"
    expect line.truncated to be yes
    expect line.keyboard.dropped >= 1 to be yes
    set table_kbd to SimPs2Keyboard.keyboard_new()
    set table_kbd.set2_names to SimPs2Keyboard.pk_list_set(table_kbd.set2_names, 28, "a\u200bb")
    set table_kbd.set2_names to SimPs2Keyboard.pk_list_set(table_kbd.set2_names, 29, "x\u061cy")
    set sane_table to SimPs2Keyboard.pk_sane_name_table(table_kbd.set2_names)
    expect sane_table[28] to be ""
    expect sane_table[29] to be ""
    set sanitized_kbd to SimPs2Keyboard.keyboard_sane(table_kbd)
    expect sanitized_kbd.set2_names[28] to be ""
    expect sanitized_kbd.set2_names[29] to be ""
    set pressed_kbd to SimPs2Keyboard.keyboard_new()
    set pressed_kbd.pressed to ["left_shift", "a\u200bb"]
    set pressed_sane to SimPs2Keyboard.keyboard_sane(pressed_kbd)
    expect pressed_sane.pressed to be ["left_shift"]
    expect pressed_sane.dropped >= 1 to be yes
end
test "ps2-keyboard-irq: desync healing and bad-state delivery clear and account buffered bytes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set busy to SimPs2Keyboard.keyboard_send(kbd, 28)
    set queued to SimPs2Keyboard.keyboard_send(busy.keyboard, 50)
    set ctrl to queued.keyboard.controller
    set ctrl.out to [28, 29]
    set ctrl.response_flags to [no]
    set desynced to queued.keyboard
    set desynced.controller to ctrl
    set delivered to SimPs2Keyboard.keyboard_deliver(desynced, 30)
    expect delivered.ok to be no
    expect delivered.reason to be "fail_closed"
    expect delivered.keyboard.failed_closed to be yes
    expect length(delivered.keyboard.controller.out) to be 0
    expect length(delivered.keyboard.controller.response_flags) to be 0
    expect delivered.keyboard.controller.dropped >= 2 to be yes
    set irq_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set busy2 to SimPs2Keyboard.keyboard_send(irq_kbd, 28)
    set queued2 to SimPs2Keyboard.keyboard_send(busy2.keyboard, 50)
    set ctrl2 to queued2.keyboard.controller
    set ctrl2.out to [28, 29]
    set ctrl2.response_flags to [no]
    set queued2_keyboard to queued2.keyboard
    set queued2_keyboard.controller to ctrl2
    set serviced to SimPs2Keyboard.keyboard_irq(queued2_keyboard)
    expect serviced.ok to be no
    expect serviced.reason to be "bad_controller_state"
    expect serviced.keyboard.failed_closed to be yes
    expect serviced.keyboard.inbox to be []
    expect serviced.keyboard.controller.dropped >= 2 to be yes
    expect serviced.keyboard.dropped >= 2 to be yes
    set bad_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_busy to SimPs2Keyboard.keyboard_send(bad_kbd, 28)
    set bad_queued to SimPs2Keyboard.keyboard_send(bad_busy.keyboard, 50)
    set bad_ctrl to bad_queued.keyboard.controller
    set bad_ctrl.bad_state to yes
    set bad_base to bad_queued.keyboard
    set bad_base.controller to bad_ctrl
    set bad_delivered to SimPs2Keyboard.keyboard_deliver(bad_base, 30)
    expect bad_delivered.ok to be no
    expect bad_delivered.reason to be "bad_controller_state"
    expect bad_delivered.keyboard.inbox to be []
    expect bad_delivered.keyboard.controller.out to be []
    expect bad_delivered.keyboard.controller.response_flags to be []
    expect bad_delivered.keyboard.controller.pending to be ""
    expect bad_delivered.keyboard.controller.inbuf to be 0
    expect bad_delivered.keyboard.bad_state to be yes
    expect bad_delivered.keyboard.controller.dropped >= 3 to be yes
    expect bad_delivered.keyboard.dropped >= 3 to be yes
    set bad_irq_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_irq_sent to SimPs2Keyboard.keyboard_send(bad_irq_kbd, 28)
    set bad_irq_queued to SimPs2Keyboard.keyboard_send(bad_irq_sent.keyboard, 50)
    set bad_irq_ctrl to bad_irq_queued.keyboard.controller
    set bad_irq_ctrl.bad_state to yes
    set bad_irq_base to bad_irq_queued.keyboard
    set bad_irq_base.controller to bad_irq_ctrl
    set bad_irq_serviced to SimPs2Keyboard.keyboard_irq(bad_irq_base)
    expect bad_irq_serviced.ok to be no
    expect bad_irq_serviced.reason to be "bad_controller_state"
    expect bad_irq_serviced.keyboard.inbox to be []
    expect bad_irq_serviced.keyboard.controller.out to be []
    expect bad_irq_serviced.keyboard.controller.dropped >= 2 to be yes
    expect bad_irq_serviced.keyboard.dropped >= 2 to be yes
end
test "ps2-keyboard-irq: pause replay flood aborts deterministically with replay_cap"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set flood to []
    repeat 200 times
        set flood to push(flood, 225)
        set flood to push(flood, 20)
        set flood to push(flood, 28)
    end
    set capped to SimPs2Keyboard.pk_decode_replay(kbd, flood)
    expect capped.ok to be no
    expect capped.reason to be "replay_cap"
    expect capped.truncated to be yes
    expect is_list(capped.events) to be yes
    expect capped.keyboard.pause_remaining to be 0
    expect length(capped.keyboard.pause_expected) to be 0
    expect length(capped.keyboard.pause_buffer) to be 0
    expect capped.keyboard.extended to be no
    expect capped.keyboard.break_pending to be no
    expect capped.keyboard.dropped > 0 to be yes
    set after to SimPs2Keyboard.pk_decode_replay(capped.keyboard, [28])
    expect after.ok to be yes
    expect after.text to be "a"
    set huge to []
    repeat PS2_REPLAY_CAP + 1 times
        set huge to push(huge, 28)
    end
    set over to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), huge)
    expect over.ok to be no
    expect over.reason to be "replay_cap"
    expect over.keyboard.dropped to be PS2_REPLAY_CAP + 1
end
test "ps2-keyboard-irq: unicode sanitizer uses an allowlist and strips invisible controls"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a\u200bb", "\u00adc", "\u202ed", "\ufeffe", "\ufe0ff", "\u2060g", "éß日本"]
    set clean to SimPs2Keyboard.pk_keyboard_queue_entries_sane(kbd)
    expect clean.queue to be ["ab", "c", "d", "e", "f", "g", "éß日本"]
    expect clean.dropped to be 6
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u200b") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u00ad") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\ufeff") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\ufe0f") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u2060") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u202e") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u0085") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u0001") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("é") to be no
    expect SimPs2Keyboard.pk_char_has_unsafe_control("日") to be no
    set typed to SimPs2Keyboard.pk_typed_append(SimPs2Keyboard.keyboard_new(), "x\u200by\u202ez")
    expect typed.typed to be "xyz"
    expect typed.dropped to be 2
end
test "ps2-keyboard-irq: typed append scrubs injected control and invisible characters"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set appended to SimPs2Keyboard.pk_typed_append(kbd, "a\u0001b\u200bc\n\t")
    expect appended.typed to be "abc\n\t"
    expect appended.typed_chars to be 5
    expect appended.typed_bytes to be 5
    expect appended.typed_ascii to be yes
    expect appended.dropped to be 2
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to "evil"
    set forged.typed_chars to 4
    set forged.typed_bytes to 4
    set forged.typed_ascii to yes
    set forged.typed_verified to "evil"
    set forged.typed_verified_bytes to 4
    set forged.typed_verified_ascii to yes
    set decoded to SimPs2Keyboard.keyboard_decode(forged, 28)
    expect decoded.keyboard.typed to be "evila"
    expect decoded.keyboard.typed_chars to be 5
end
test "ps2-keyboard-irq: queue sanitizer accounts for split-segment tail drops"
    import SimPs2Keyboard
    set norm to SimPs2Keyboard.pk_queue_text_normalize("\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n", PS2_QUEUE_ENTRY_CAP)
    expect length(norm.segments) to be PS2_QUEUE_ENTRY_CAP
    expect norm.dropped to be 2
    set queue to ["\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n"]
    repeat 4090 times
        set queue to push(queue, "x")
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to queue
    set kbd.queue_index to 0
    set kbd.dropped to 0
    set cleaned to SimPs2Keyboard.pk_queue_sanitize_entry(kbd, 0)
    expect length(cleaned.queue) to be PS2_QUEUE_CAP
    expect cleaned.dropped to be 10
    expect cleaned.queue[0] to be "\n"
    expect cleaned.queue[15] to be "\n"
    expect cleaned.queue[16] to be "x"
    expect cleaned.queue[PS2_QUEUE_CAP - 1] to be "x"
    set again to SimPs2Keyboard.pk_queue_sanitize_entry(cleaned, 0)
    expect length(again.queue) to be PS2_QUEUE_CAP
    expect again.dropped to be 10
end
test "ps2-keyboard-irq: forged typed cache with matching anchor still recomputes bytes and controls"
    import SimPs2Keyboard
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to "é"
    set forged.typed_chars to 1
    set forged.typed_bytes to 1
    set forged.typed_ascii to yes
    set forged.typed_verified to "é"
    set forged.typed_verified_bytes to 1
    set forged.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(forged)
    expect sane.typed to be "é"
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be no
    expect sane.typed_verified_bytes to be 2
    expect sane.typed_verified_ascii to be no
    set ctrl_forged to SimPs2Keyboard.keyboard_new()
    set ctrl_forged.typed to "a\u0001b"
    set ctrl_forged.typed_chars to 3
    set ctrl_forged.typed_bytes to 3
    set ctrl_forged.typed_ascii to yes
    set ctrl_forged.typed_verified to "a\u0001b"
    set ctrl_forged.typed_verified_bytes to 3
    set ctrl_forged.typed_verified_ascii to yes
    set ctrl_forged.dropped to 0
    set ctrl_sane to SimPs2Keyboard.pk_typed_sane(ctrl_forged)
    expect ctrl_sane.typed to be "ab"
    expect ctrl_sane.typed_bytes to be 2
    expect ctrl_sane.typed_chars to be 2
    expect ctrl_sane.dropped to be 1
end
test "ps2-keyboard-irq: mixed invalid replay batches charge every discarded byte"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set replay to SimPs2Keyboard.pk_decode_replay(kbd, [28, 29, 1.5, 30])
    expect replay.ok to be no
    expect replay.reason to be "bad_byte"
    expect replay.text to be ""
    expect length(replay.events) to be 0
    expect replay.keyboard.dropped to be 4
    expect replay.keyboard.resyncs to be 1
    expect replay.keyboard.bytes to be 0
    set valid to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), [28, 29])
    expect valid.ok to be yes
    expect valid.keyboard.dropped to be 0
    expect valid.text to be "aw"
end
test "ps2-keyboard-irq: newline queue entries stay clean without rebuild or drops"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_queue_entry_clean("\n") to be yes
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.queue to ["\n", "\n", "a"]
    set kbd.queue_index to 1
    set kbd.dropped to 0
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    expect sane.queue to be ["\n", "\n", "a"]
    expect sane.queue_index to be 1
    expect sane.dropped to be 0
    set again to SimPs2Keyboard.keyboard_sane(sane)
    expect again.queue to be ["\n", "\n", "a"]
    expect again.queue_index to be 1
    expect again.dropped to be 0
end
test "ps2-keyboard-irq: disabled controller receive clears stale IRQ while preserving pending output"
    import SimPs2Keyboard
    set base to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set sent to SimPs2Keyboard.keyboard_send(base, 28)
    expect sent.ok to be yes
    set ctrl to sent.keyboard.controller
    expect SimPs2Keyboard.controller_irq_line(ctrl) to be 1
    set ctrl.irq_level to 1
    set ctrl.keyboard_enabled to no
    set blocked to SimPs2Keyboard.controller_receive(ctrl, 29)
    expect blocked.ok to be no
    expect blocked.reason to be "keyboard_disabled"
    expect blocked.irq to be 0
    expect blocked.controller.irq_level to be 0
    expect SimPs2Keyboard.controller_pending_output(blocked.controller) to be 1
    expect blocked.controller.dropped to be 1
    set enabled to SimPs2Keyboard.controller_command(blocked.controller, PS2_CMD_ENABLE_KBD)
    expect enabled.ok to be yes
    expect SimPs2Keyboard.controller_irq_line(enabled.controller) to be 1
    expect enabled.controller.irq_level to be 1
end

test "ps2-keyboard-irq: desynced push receive command and non-list boundaries fail closed"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28]
    set ctrl.response_flags to []
    set ctrl.dropped to 0
    set pushed to SimPs2Keyboard.controller_try_push_output(ctrl, 30)
    expect pushed.ok to be no
    expect pushed.reason to be "bad_controller_state"
    expect pushed.controller.out to be []
    expect pushed.controller.response_flags to be []
    expect pushed.controller.out_index to be 0
    expect pushed.controller.dropped to be 2
    expect pushed.controller.overrun to be yes
    set one_list to SimPs2Keyboard.controller_new()
    set one_list.out to [28]
    set one_list.response_flags to nothing
    set one_list.dropped to 0
    set receive_desync to SimPs2Keyboard.controller_receive(one_list, 29)
    expect receive_desync.ok to be no
    expect receive_desync.reason to be "bad_controller_state"
    expect receive_desync.controller.out to be []
    expect receive_desync.controller.response_flags to be []
    expect receive_desync.controller.dropped to be 2
    set cmd_desync_base to SimPs2Keyboard.controller_new()
    set cmd_desync_base.out to [28]
    set cmd_desync_base.response_flags to nothing
    set cmd_desync_base.dropped to 0
    set cmd_desync to SimPs2Keyboard.controller_command(cmd_desync_base, PS2_CMD_READ_CONFIG)
    expect cmd_desync.ok to be no
    expect cmd_desync.reason to be "bad_controller_state"
    expect cmd_desync.controller.dropped to be 2
    set both_none to SimPs2Keyboard.controller_new()
    set both_none.out to nothing
    set both_none.response_flags to nothing
    set none_push to SimPs2Keyboard.controller_try_push_output(both_none, 28)
    expect none_push.ok to be yes
    expect none_push.controller.out to be [28]
    expect none_push.controller.response_flags to be [no]
end
test "ps2-keyboard-irq: forged long typed NUL control anchor cannot launder through decode"
    import SimPs2Keyboard
    set base to "x"
    repeat 12 times
        set base to base + base
    end
    set tainted to base + "\u0000"
    expect length(tainted) to be PS2_QUEUE_CAP + 1
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to tainted
    set forged.typed_chars to length(tainted)
    set forged.typed_bytes to length(tainted)
    set forged.typed_ascii to yes
    set forged.typed_verified to tainted
    set forged.typed_verified_bytes to length(tainted)
    set forged.typed_verified_ascii to yes
    set decoded to SimPs2Keyboard.keyboard_decode(forged, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.typed to be base + "a"
    expect decoded.keyboard.typed_chars to be PS2_QUEUE_CAP + 1
    expect decoded.keyboard.typed_bytes to be PS2_QUEUE_CAP + 1
    expect decoded.keyboard.typed_ascii to be yes
    expect decoded.keyboard.typed_verified to be base + "a"
    expect decoded.keyboard.dropped to be 1
end
test "ps2-keyboard-irq: self-test attestation uses a keyed HMAC-SHA256 contract"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_attest_mix(1) to be 141
    expect SimPs2Keyboard.pk_checksum_mix(1) to be SimPs2Keyboard.pk_attest_mix(1)
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect SimPs2Keyboard.keyboard_require_init(healthy).ok to be yes
    expect healthy.controller.self_test_token > 0 to be yes
    expect SimPs2Keyboard.pk_self_test_token(healthy.controller.self_test_seq) to be 0
    expect healthy.attest_token to be healthy.controller.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(healthy.controller) to be yes
    expect SimPs2Keyboard.pk_controller_attest_material(healthy.controller) to be yes

    set forged to healthy
    set fctrl to forged.controller
    set fctrl.self_test_token to fctrl.self_test_token + 1
    set forged.controller to fctrl
    expect SimPs2Keyboard.pk_controller_attested(fctrl) to be no
    expect SimPs2Keyboard.pk_controller_attest_material(fctrl) to be no
    expect SimPs2Keyboard.keyboard_require_init(forged).ok to be no

    set oracle_forged to healthy
    set ofctrl to oracle_forged.controller
    set ofseq to ofctrl.self_test_seq + 1
    set ofctrl.self_test_seq to ofseq
    set ofctrl.self_test_token to SimPs2Keyboard.pk_self_test_token(ofseq)
    set oracle_forged.controller to ofctrl
    set oracle_forged.attest_token to ofctrl.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(ofctrl) to be no
    expect SimPs2Keyboard.keyboard_require_init(oracle_forged).ok to be no

    set swapped to healthy
    set swctrl to swapped.controller
    set swctrl.attest_nonce to "another-valid-controller-nonce"
    expect SimPs2Keyboard.pk_controller_attested(swctrl) to be no
    expect SimPs2Keyboard.pk_controller_attest_material(swctrl) to be no

    set mismatch to healthy
    set mismatch.attest_token to healthy.attest_token + 1
    expect SimPs2Keyboard.keyboard_require_init(mismatch).ok to be no
    set missing to healthy
    set mctrl to missing.controller
    set mctrl.self_test_ok to no
    set missing.controller to mctrl
    expect SimPs2Keyboard.keyboard_require_init(missing).ok to be no
    set seq_mismatch to healthy
    set sctrl to seq_mismatch.controller
    set sctrl.self_test_seq to sctrl.self_test_seq + 1
    set seq_mismatch.controller to sctrl
    expect SimPs2Keyboard.keyboard_require_init(seq_mismatch).ok to be no
end
test "ps2-keyboard-irq: controller bad_state rejects every low-level controller API fail-closed"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.bad_state to yes
    set recv to SimPs2Keyboard.controller_receive(ctrl, 28)
    expect recv.ok to be no
    expect recv.reason to be "bad_controller_state"
    expect recv.controller.bad_state to be yes
    expect recv.controller.dropped >= 1 to be yes
    expect length(recv.controller.out) to be 0
    set cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_READ_CONFIG)
    expect cmd.ok to be no
    expect cmd.reason to be "bad_controller_state"
    expect cmd.controller.commands to be 0
    expect cmd.controller.last_command to be 0
    set wr to SimPs2Keyboard.controller_write_data(ctrl, 1)
    expect wr.ok to be no
    expect wr.reason to be "bad_controller_state"
    expect wr.controller.writes to be 0
    expect wr.controller.data_writes to be 0
    set pushed to SimPs2Keyboard.controller_try_push_marked(ctrl, 28, no)
    expect pushed.ok to be no
    expect pushed.reason to be "bad_controller_state"
    expect length(pushed.controller.out) to be 0
    set pushed_out to SimPs2Keyboard.controller_try_push_output(ctrl, 28)
    expect pushed_out.ok to be no
    expect pushed_out.reason to be "bad_controller_state"
    set pushed_resp to SimPs2Keyboard.controller_try_push_response(ctrl, 250)
    expect pushed_resp.ok to be no
    expect pushed_resp.reason to be "bad_controller_state"
    set read to SimPs2Keyboard.controller_read_data(ctrl)
    expect read.ok to be no
    expect read.reason to be "bad_controller_state"
    expect read.controller.out to be []
    set pend to SimPs2Keyboard.controller_new()
    set pend.bad_state to yes
    set pend.pending to "write_config"
    set pend.inbuf to 1
    set pend_wr to SimPs2Keyboard.controller_write_data(pend, 1)
    expect pend_wr.ok to be no
    expect pend_wr.reason to be "bad_controller_state"
    expect pend_wr.controller.writes to be 0
    expect pend_wr.controller.config to be 0
    expect pend_wr.controller.bad_state to be yes
    set corrupt to SimPs2Keyboard.pk_controller_sane({kind: "not-i8042"})
    expect corrupt.bad_state to be yes
    set corrupt_recv to SimPs2Keyboard.controller_receive(corrupt, 28)
    expect corrupt_recv.ok to be no
    expect corrupt_recv.reason to be "bad_controller_state"
    set corrupt_cmd to SimPs2Keyboard.controller_command(corrupt, PS2_CMD_READ_CONFIG)
    expect corrupt_cmd.ok to be no
    expect corrupt_cmd.reason to be "bad_controller_state"
    set corrupt_read to SimPs2Keyboard.controller_read_data(corrupt)
    expect corrupt_read.ok to be no
    expect corrupt_read.reason to be "bad_controller_state"
    set weird to SimPs2Keyboard.controller_new()
    set weird.bad_state to "yes"
    set weird_sane to SimPs2Keyboard.pk_controller_sane(weird)
    expect weird_sane.bad_state to be yes
    set weird_recv to SimPs2Keyboard.controller_receive(weird_sane, 28)
    expect weird_recv.ok to be no
    expect weird_recv.reason to be "bad_controller_state"
end
test "ps2-keyboard-irq: pk_typed_ascii_clean enforces ASCII and the allowlist"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_typed_ascii_clean("hello world") to be yes
    expect SimPs2Keyboard.pk_typed_ascii_clean("") to be yes
    expect SimPs2Keyboard.pk_typed_ascii_clean("line\n\ttab") to be yes
    expect SimPs2Keyboard.pk_typed_ascii_clean("é\u200b\u202e") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean("é") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean("\u200b") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean("\u202e") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean("a\u0001b") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean("a\u007fb") to be no
    expect SimPs2Keyboard.pk_typed_ascii_clean(42) to be no
end
test "ps2-keyboard-irq: pk_char_has_unsafe_control rejects multi-codepoint and mismatched-length inputs"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_char_has_unsafe_control("a\u202e") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u202ea") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("ab") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("éa") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("日a") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("a") to be no
    expect SimPs2Keyboard.pk_char_has_unsafe_control("é") to be no
    expect SimPs2Keyboard.pk_char_has_unsafe_control("日") to be no
    expect SimPs2Keyboard.pk_char_has_unsafe_control("") to be no
end
test "ps2-keyboard-irq: pk_queue_admit scrubs controls invisible characters and newlines"
    import SimPs2Keyboard
    set admitted to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "a\u0001b\u200bc")
    expect admitted.ok to be yes
    expect admitted.keyboard.queue to be ["abc"]
    expect admitted.keyboard.dropped >= 1 to be yes
    set multiline to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "a\nb")
    expect multiline.ok to be yes
    expect multiline.keyboard.queue to be ["a", "\n", "b"]
    set bidi to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "x\u202ey")
    expect bidi.keyboard.queue to be ["xy"]
    expect bidi.keyboard.dropped >= 1 to be yes
    set only_bad to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "\u0001\u200b")
    expect only_bad.keyboard.queue to be [""]
    set clean_admit to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), "ok")
    expect clean_admit.keyboard.queue to be ["ok"]
    expect clean_admit.keyboard.dropped to be 0
end
test "ps2-keyboard-irq: typed fast paths verify content invariants instead of trusting metadata"
    import SimPs2Keyboard
    set forged to SimPs2Keyboard.keyboard_new()
    set forged.typed to "a\u0001b"
    set forged.typed_chars to 3
    set forged.typed_bytes to 3
    set forged.typed_ascii to yes
    set forged.typed_verified to "a\u0001b"
    set forged.typed_verified_bytes to 3
    set forged.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(forged)
    expect sane.typed to be "ab"
    expect sane.typed_chars to be 2
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be yes
    expect sane.dropped >= 1 to be yes
    set decoded to SimPs2Keyboard.keyboard_decode(forged, 28)
    expect decoded.ok to be yes
    expect decoded.keyboard.typed to be "aba"
    expect decoded.keyboard.typed_chars to be 3
    expect decoded.keyboard.typed_bytes to be 3
    expect decoded.keyboard.typed_ascii to be yes
    set multi to SimPs2Keyboard.keyboard_new()
    set multi.typed to "é"
    set multi.typed_chars to 1
    set multi.typed_bytes to 1
    set multi.typed_ascii to yes
    set multi.typed_verified to "é"
    set multi.typed_verified_bytes to 1
    set multi.typed_verified_ascii to yes
    set msane to SimPs2Keyboard.pk_typed_sane(multi)
    expect msane.typed to be "é"
    expect msane.typed_bytes to be 2
    expect msane.typed_ascii to be no
    set mdecoded to SimPs2Keyboard.keyboard_decode(multi, 28)
    expect mdecoded.ok to be yes
    expect mdecoded.keyboard.typed to be "éa"
    expect mdecoded.keyboard.typed_chars to be 2
    expect mdecoded.keyboard.typed_bytes to be 3
    expect mdecoded.keyboard.typed_ascii to be no
end
test "ps2-keyboard-irq: decode queue trim preserves cursor and never replays consumed entries"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    set total to PS2_QUEUE_CAP + 20
    repeat total - 10 times
        set q to push(q, "z")
    end
    repeat 10 times
        set q to push(q, "y")
    end
    set kbd.queue to q
    set kbd.queue_index to PS2_QUEUE_CAP + 10
    set kbd.dropped to 0
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect length(decoded.keyboard.queue) <= PS2_QUEUE_CAP to be yes
    expect decoded.keyboard.dropped to be 20
    expect decoded.keyboard.queue_index to be 0
    expect length(decoded.keyboard.queue) to be 11
    set ch to SimPs2Keyboard.keyboard_read_char(decoded.keyboard)
    expect ch.ok to be yes
    expect ch.text to be "y"
end
test "ps2-keyboard-irq: fullwidth table names normalize and non-ASCII fast path falls back safely"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to SimPs2Keyboard.pk_list_set(kbd.set2_names, 28, "\uff41")
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect decoded.event.name to be "a"
    set dirty to SimPs2Keyboard.keyboard_new()
    set dirty.set2_names to SimPs2Keyboard.pk_list_set(dirty.set2_names, 29, "\uff42\u200b")
    set dirty_decoded to SimPs2Keyboard.keyboard_decode(dirty, 29)
    expect dirty_decoded.ok to be yes
    expect dirty_decoded.event.name to be "unknown"
    expect dirty_decoded.keyboard.unknown to be 1
    set direct to SimPs2Keyboard.pk_name_at(["", "\uff43"], 1)
    expect direct to be "c"
    set norm to SimPs2Keyboard.pk_queue_text_normalize("\uff41\uff42", PS2_QUEUE_ENTRY_CAP)
    expect norm.segments to be ["ab"]
    expect norm.normalized to be yes
    set typed to SimPs2Keyboard.pk_typed_append(SimPs2Keyboard.keyboard_new(), "\uff58")
    expect typed.typed to be "x"
    expect typed.typed_ascii to be yes
end
test "ps2-keyboard-irq: repeated failed gates do not inflate dropped"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set first to SimPs2Keyboard.keyboard_gate_send_bytes(kbd, [28])
    expect first.ok to be no
    expect first.dropped to be 1
    expect first.keyboard.dropped to be 1
    set second to SimPs2Keyboard.keyboard_gate_send_bytes(first.keyboard, [28])
    expect second.ok to be no
    expect second.dropped to be 0
    expect second.keyboard.dropped to be 1
    set third to SimPs2Keyboard.keyboard_gate_irq(second.keyboard)
    expect third.ok to be no
    expect third.keyboard.dropped to be 1
    set fourth to SimPs2Keyboard.keyboard_gate_read_line(third.keyboard)
    expect fourth.ok to be no
    expect fourth.keyboard.dropped to be 1
    set fifth to SimPs2Keyboard.keyboard_gate_send(third.keyboard, 28)
    expect fifth.ok to be no
    expect fifth.keyboard.dropped to be 1
end
test "ps2-keyboard-irq: E1 replay flood is bounded and reports explicit partial loss"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set flood to []
    repeat 500 times
        set flood to push(flood, 225)
    end
    set capped to SimPs2Keyboard.pk_decode_replay(kbd, flood)
    expect capped.ok to be no
    expect capped.reason to be "replay_cap"
    expect capped.truncated to be yes
    expect capped.dropped > 0 to be yes
    expect capped.keyboard.dropped > 0 to be yes
    expect capped.keyboard.pause_remaining to be 0
    expect capped.keyboard.extended to be no
    expect capped.keyboard.break_pending to be no
    expect length(capped.events) <= 500 to be yes
    set after to SimPs2Keyboard.pk_decode_replay(capped.keyboard, [28])
    expect after.ok to be yes
    expect after.text to be "a"
    set mixed to []
    set mixed to push(mixed, 28)
    repeat 400 times
        set mixed to push(mixed, 225)
    end
    set partial to SimPs2Keyboard.pk_decode_replay(SimPs2Keyboard.keyboard_new(), mixed)
    expect partial.ok to be no
    expect partial.reason to be "replay_cap"
    expect partial.truncated to be yes
    expect partial.text to be "a"
    expect length(partial.events) >= 1 to be yes
    expect partial.dropped > 0 to be yes
end
test "ps2-keyboard-irq: loss accounting counts every dropped character"
    import SimPs2Keyboard
    set norm to SimPs2Keyboard.pk_queue_text_normalize("\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n", PS2_QUEUE_ENTRY_CAP)
    expect norm.dropped to be 2
    set ctrl to SimPs2Keyboard.pk_queue_text_normalize("a\u0001b\u0002c", PS2_QUEUE_ENTRY_CAP)
    expect ctrl.segments to be ["abc"]
    expect ctrl.dropped to be 2
    set long_entry to ""
    repeat PS2_QUEUE_ENTRY_CAP * 8 times
        set long_entry to long_entry + "x"
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to [long_entry, "\n"]
    set ch to SimPs2Keyboard.keyboard_read_char(kbd)
    expect ch.keyboard.dropped to be PS2_QUEUE_ENTRY_CAP * 7
end
test "ps2-keyboard-irq: controller output capacity is absolute and overrun accounting is exact"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    expect length(ctrl.out) to be 0
    expect ctrl.out_index to be 0
    set first to SimPs2Keyboard.controller_try_push_output(ctrl, 28)
    expect first.ok to be yes
    expect first.controller.out to be [28]
    expect first.controller.response_flags to be [no]
    expect length(first.controller.out) to be PS2_OUT_CAP
    expect first.controller.out_index to be 0
    expect first.controller.dropped to be 0
    expect first.controller.overrun to be no
    set second to SimPs2Keyboard.controller_try_push_output(first.controller, 29)
    expect second.ok to be no
    expect second.reason to be "overrun"
    expect second.controller.out to be [28]
    expect second.controller.response_flags to be [no]
    expect length(second.controller.out) to be PS2_OUT_CAP
    expect second.controller.out_index to be 0
    expect second.controller.dropped to be 1
    expect second.controller.overrun to be yes
    set read to SimPs2Keyboard.controller_read_data(second.controller)
    expect read.ok to be yes
    expect read.value to be 28
    expect read.response to be no
    expect read.controller.out to be []
    expect read.controller.response_flags to be []
    expect read.controller.out_index to be 0
    expect read.controller.dropped to be 1
    expect read.controller.overrun to be no
    expect read.controller.reads to be 1
    set consumed to SimPs2Keyboard.controller_new()
    set consumed.out to [28]
    set consumed.response_flags to [no]
    set consumed.out_index to 1
    set pushed to SimPs2Keyboard.controller_try_push_output(consumed, 29)
    expect pushed.ok to be yes
    expect pushed.controller.out to be [29]
    expect pushed.controller.response_flags to be [no]
    expect pushed.controller.out_index to be 0
    expect length(pushed.controller.out) to be PS2_OUT_CAP
    expect pushed.controller.dropped to be 0
    expect pushed.controller.reads to be 0
end
test "ps2-keyboard-irq: over-capacity controller output is truncated with exact drop counts"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 29, 30]
    set ctrl.response_flags to [no, no, no]
    set ctrl.dropped to 0
    set pushed to SimPs2Keyboard.controller_try_push_output(ctrl, 31)
    expect pushed.ok to be no
    expect pushed.reason to be "overrun"
    expect pushed.controller.out to be [28]
    expect pushed.controller.response_flags to be [no]
    expect length(pushed.controller.out) to be PS2_OUT_CAP
    expect pushed.controller.out_index to be 0
    expect pushed.controller.dropped to be 3
    expect pushed.controller.overrun to be yes
    set rctrl to SimPs2Keyboard.controller_new()
    set rctrl.out to [28, 29]
    set rctrl.response_flags to [no, no]
    set rctrl.dropped to 0
    set recv to SimPs2Keyboard.controller_receive(rctrl, 30)
    expect recv.ok to be no
    expect recv.reason to be "overrun"
    expect recv.controller.out to be [28]
    expect recv.controller.response_flags to be [no]
    expect length(recv.controller.out) to be PS2_OUT_CAP
    expect recv.controller.out_index to be 0
    expect recv.controller.dropped to be 2
    expect recv.controller.overrun to be yes
    set drained to SimPs2Keyboard.controller_read_data(recv.controller)
    expect drained.ok to be yes
    expect drained.value to be 28
    expect drained.controller.out to be []
    expect drained.controller.dropped to be 2
end
test "ps2-keyboard-irq: non-list controller output and response flags fail closed by type"
    import SimPs2Keyboard
    set text_out to SimPs2Keyboard.controller_new()
    set text_out.out to "28"
    set text_out.response_flags to []
    set text_out.dropped to 0
    set pushed to SimPs2Keyboard.controller_try_push_output(text_out, 29)
    expect pushed.ok to be no
    expect pushed.reason to be "bad_controller_state"
    expect pushed.controller.out to be []
    expect pushed.controller.response_flags to be []
    expect pushed.controller.out_index to be 0
    expect pushed.controller.dropped to be 1
    expect pushed.controller.overrun to be yes
    set num_flags to SimPs2Keyboard.controller_new()
    set num_flags.out to []
    set num_flags.response_flags to 7
    set num_flags.dropped to 0
    set recv to SimPs2Keyboard.controller_receive(num_flags, 28)
    expect recv.ok to be no
    expect recv.reason to be "bad_controller_state"
    expect recv.controller.out to be []
    expect recv.controller.response_flags to be []
    expect recv.controller.out_index to be 0
    expect recv.controller.pending to be ""
    expect recv.controller.inbuf to be 0
    expect recv.controller.dropped to be 1
    expect recv.controller.overrun to be yes
    set dict_out to SimPs2Keyboard.controller_new()
    set dict_out.out to {kind: "not-a-list"}
    set dict_out.response_flags to []
    set dict_out.dropped to 0
    set cmd to SimPs2Keyboard.controller_command(dict_out, PS2_CMD_READ_CONFIG)
    expect cmd.ok to be no
    expect cmd.reason to be "bad_controller_state"
    expect cmd.controller.out to be []
    expect cmd.controller.response_flags to be []
    expect cmd.controller.commands to be 0
    expect cmd.controller.last_command to be 0
    expect cmd.controller.dropped to be 1
    set both_text to SimPs2Keyboard.controller_new()
    set both_text.out to "x"
    set both_text.response_flags to "y"
    set both_text.dropped to 0
    set wr to SimPs2Keyboard.controller_write_data(both_text, 1)
    expect wr.ok to be no
    expect wr.reason to be "bad_controller_state"
    expect wr.controller.out to be []
    expect wr.controller.response_flags to be []
    expect wr.controller.dropped to be 1
    expect wr.controller.writes to be 0
end
test "ps2-keyboard-irq: name-table entries are ASCII-only and byte-capped without splitting UTF-8"
    import SimPs2Keyboard
    set long_ascii to ""
    repeat 40 times
        set long_ascii to long_ascii + "x"
    end
    expect SimPs2Keyboard.pk_name_at([long_ascii], 0) to be "xxxxxxxxxxxxxxxx"
    expect length(bytes_from_text(SimPs2Keyboard.pk_name_at([long_ascii], 0))) to be PS2_QUEUE_ENTRY_CAP
    set wide_rows to ""
    repeat 40 times
        set wide_rows to wide_rows + "\uff58"
    end
    expect SimPs2Keyboard.pk_name_at([wide_rows], 0) to be "xxxxxxxxxxxxxxxx"
    expect length(bytes_from_text(SimPs2Keyboard.pk_name_at([wide_rows], 0))) to be PS2_QUEUE_ENTRY_CAP
    set rows to ""
    repeat 16 times
        set rows to rows + "é"
    end
    set capped_rows to SimPs2Keyboard.pk_name_at([rows], 0)
    expect capped_rows to be ""
    set suffix to ""
    repeat 15 times
        set suffix to suffix + "a"
    end
    set boundary to suffix + "é"
    set capped_boundary to SimPs2Keyboard.pk_name_at([boundary], 0)
    expect capped_boundary to be ""
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to SimPs2Keyboard.pk_list_set(kbd.set2_names, 28, boundary)
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.event.name to be "unknown"
    expect decoded.text to be ""
    set kbd_rows to SimPs2Keyboard.keyboard_new()
    set kbd_rows.set1_names to SimPs2Keyboard.pk_list_set(kbd_rows.set1_names, 30, rows)
    set kbd_rows.scancode_set to 1
    set decoded_rows to SimPs2Keyboard.keyboard_decode(kbd_rows, 30)
    expect decoded_rows.ok to be yes
    expect decoded_rows.event.name to be "unknown"
    set mixed to SimPs2Keyboard.keyboard_new()
    set mixed.set2_names to SimPs2Keyboard.pk_list_set(mixed.set2_names, 28, "\uff41日")
    set mixed_decoded to SimPs2Keyboard.keyboard_decode(mixed, 28)
    expect mixed_decoded.ok to be yes
    expect mixed_decoded.event.name to be "unknown"
    expect mixed_decoded.text to be ""
end
test "ps2-keyboard-irq: name tables reject allowlisted Unicode and enforce ASCII invariants"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_name_at(["é"], 0) to be ""
    expect SimPs2Keyboard.pk_name_at(["\u00a0"], 0) to be ""
    expect SimPs2Keyboard.pk_name_at(["日"], 0) to be ""
    expect SimPs2Keyboard.pk_name_at(["😀"], 0) to be ""
    expect SimPs2Keyboard.pk_name_at(["ß"], 0) to be ""
    expect SimPs2Keyboard.pk_name_at([nothing], 0) to be ""
    expect SimPs2Keyboard.pk_name_at([42], 0) to be ""
    expect SimPs2Keyboard.pk_name_at(["\uff41"], 0) to be "a"
    expect SimPs2Keyboard.pk_name_at(["\uff41é"], 0) to be ""
    expect SimPs2Keyboard.pk_name_entry_needs_cap("é") to be yes
    expect SimPs2Keyboard.pk_name_entry_needs_cap("\u00a0") to be yes
    expect SimPs2Keyboard.pk_name_entry_needs_cap("😀") to be yes
    expect SimPs2Keyboard.pk_name_entry_needs_cap("plain") to be no
    expect SimPs2Keyboard.pk_name_entry_needs_cap("\uff41") to be yes
    expect SimPs2Keyboard.pk_name_entry_clean("é") to be ""
    expect SimPs2Keyboard.pk_name_entry_clean("amyé") to be ""
    expect SimPs2Keyboard.pk_name_entry_clean("\uff41") to be "a"
    set table to SimPs2Keyboard.pk_sane_name_table(["ok", "é", "\u00a0", "日", "😀", "\uff41", "\uff41é", "tail"])
    expect table[0] to be "ok"
    expect table[1] to be ""
    expect table[2] to be ""
    expect table[3] to be ""
    expect table[4] to be ""
    expect table[5] to be "a"
    expect table[6] to be ""
    expect table[7] to be "tail"
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to SimPs2Keyboard.pk_sane_name_table(table)
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 33)
    expect decoded.ok to be yes
    expect decoded.event.name to be "unknown"
    expect decoded.text to be ""
end
test "ps2-keyboard-irq: linear ASCII safe scan rejects controls and non-ASCII bytes"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_text_ascii_safe("") to be yes
    expect SimPs2Keyboard.pk_text_ascii_safe("plain ascii 123") to be yes
    expect SimPs2Keyboard.pk_text_ascii_safe("a\tb\nc") to be yes
    expect SimPs2Keyboard.pk_text_ascii_safe("~") to be yes
    expect SimPs2Keyboard.pk_text_ascii_safe("\u0000") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("\r") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("\u001f") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("\u007f") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("\u0085") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("é") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("日") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("😀") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("a\u202eb") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe(nothing) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe(42) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe([1]) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe({}) to be no
    expect SimPs2Keyboard.pk_text_is_ascii("\u0000") to be yes
    expect SimPs2Keyboard.pk_text_is_ascii("\u007f") to be yes
    expect SimPs2Keyboard.pk_text_is_ascii("\u0080") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("a\tb\nc") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("\u0000") to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control("\r") to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control("\u007f") to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control("\u0085") to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control("é") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("😀") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("a\u202eb") to be yes
end
test "ps2-keyboard-irq: queue sanitizer keeps cursor within the shrunk over-cap queue"
    import SimPs2Keyboard
    set queue to []
    repeat PS2_QUEUE_CAP + 2 times
        set queue to push(queue, "x")
    end
    set queue to push(queue, "\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n")
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to queue
    set kbd.queue_index to PS2_QUEUE_CAP + 2
    set kbd.dropped to 0
    set cleaned to SimPs2Keyboard.pk_queue_sanitize_entry(kbd, PS2_QUEUE_CAP + 2)
    expect length(cleaned.queue) to be PS2_QUEUE_CAP
    expect cleaned.queue_index <= length(cleaned.queue) to be yes
    expect cleaned.queue_index to be PS2_QUEUE_CAP
    expect cleaned.dropped >= 3 to be yes
    set bad_cursor to SimPs2Keyboard.keyboard_new()
    set bad_cursor.queue to queue
    set bad_cursor.queue_index to 999999
    set bad_cursor.dropped to 0
    set cleaned_bad to SimPs2Keyboard.pk_queue_sanitize_entry(bad_cursor, PS2_QUEUE_CAP + 2)
    expect length(cleaned_bad.queue) to be PS2_QUEUE_CAP
    expect cleaned_bad.queue_index <= length(cleaned_bad.queue) to be yes
end
test "ps2-keyboard-irq: controller_write_data masks set_leds payload to three bits"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.pending to "set_leds"
    set ctrl.inbuf to 1
    set write to SimPs2Keyboard.controller_write_data(ctrl, 255)
    expect write.ok to be yes
    expect write.reason to be "set_leds"
    expect write.value to be 7
    expect write.controller.pending to be ""
    expect write.controller.inbuf to be 0
    expect write.controller.writes to be 1
    expect write.controller.data_writes to be 1
    expect write.controller.acks to be 1
    expect write.controller.dropped to be 0
    set ctrl2 to SimPs2Keyboard.controller_new()
    set ctrl2.pending to "set_leds"
    set ctrl2.inbuf to 1
    set write2 to SimPs2Keyboard.controller_write_data(ctrl2, 8)
    expect write2.ok to be yes
    expect write2.reason to be "set_leds"
    expect write2.value to be 0
    set ctrl3 to SimPs2Keyboard.controller_new()
    set ctrl3.pending to "set_leds"
    set ctrl3.inbuf to 1
    set write3 to SimPs2Keyboard.controller_write_data(ctrl3, 13)
    expect write3.ok to be yes
    expect write3.value to be KBD_LED_SCROLL + KBD_LED_CAPS
    set ctrl4 to SimPs2Keyboard.controller_new()
    set ctrl4.pending to "set_leds"
    set ctrl4.inbuf to 1
    set write4 to SimPs2Keyboard.controller_write_data(ctrl4, 300)
    expect write4.ok to be no
    expect write4.reason to be "bad_byte"
    expect write4.controller.pending to be "set_leds"
    expect write4.controller.dropped to be 1
end
test "ps2-keyboard-irq: keyboard_read_char flags newline entries explicitly"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["\n", "a"]
    set first to SimPs2Keyboard.keyboard_read_char(kbd)
    expect first.ok to be yes
    expect first.text to be "\n"
    expect first.newline to be yes
    expect first.keyboard.queue to be ["a"]
    expect first.keyboard.queue_index to be 0
    set second to SimPs2Keyboard.keyboard_read_char(first.keyboard)
    expect second.ok to be yes
    expect second.text to be "a"
    expect second.newline to be no
    expect second.keyboard.queue to be []
    set third to SimPs2Keyboard.keyboard_read_char(second.keyboard)
    expect third.ok to be no
    expect third.reason to be "empty"
    expect third.newline to be no
end
test "ps2-keyboard-irq: constant-time scan comparisons remain available"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_count_eq_scan(141, 141) to be yes
    expect SimPs2Keyboard.pk_count_eq_scan(141, 142) to be no
    expect SimPs2Keyboard.pk_count_eq_scan(141, "141") to be no
end
test "ps2-keyboard-irq: empty and malformed codepoint inputs return minus one"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_char_codepoint("") to be -1
    expect SimPs2Keyboard.pk_char_codepoint(nothing) to be -1
    expect SimPs2Keyboard.pk_char_codepoint("ab") to be -1
    expect SimPs2Keyboard.pk_char_codepoint("abc") to be -1
    expect SimPs2Keyboard.pk_char_codepoint("abcd") to be -1
    expect SimPs2Keyboard.pk_char_codepoint("abcde") to be -1
    expect SimPs2Keyboard.pk_char_codepoint("a") to be 97
    expect SimPs2Keyboard.pk_char_codepoint("\u00e9") to be 233
    expect SimPs2Keyboard.pk_char_codepoint("\u4e2d") to be 20013
    expect SimPs2Keyboard.pk_char_codepoint("\uff41") to be 65345
end

test "ps2-keyboard-irq: controller resync clears pending command parser state"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    set pending to cmd.controller
    expect pending.pending to be "write_config"
    expect pending.inbuf to be 1
    expect pending.last_was_command to be yes
    set resynced to SimPs2Keyboard.controller_resync(pending)
    expect resynced.pending to be ""
    expect resynced.inbuf to be 0
    expect resynced.last_was_command to be no
    expect resynced.config to be 0
    expect resynced.resyncs to be 1
    set write to SimPs2Keyboard.controller_write_data(resynced, 1)
    expect write.ok to be yes
    expect write.reason to be "keyboard_command"
    expect write.controller.config to be 0
    expect write.controller.pending to be ""
    set stale to SimPs2Keyboard.controller_new()
    set stale.pending to "set_leds"
    set stale.inbuf to 1
    set stale.last_was_command to yes
    set staleclean to SimPs2Keyboard.controller_resync(stale)
    expect staleclean.pending to be ""
    expect staleclean.inbuf to be 0
    expect staleclean.last_was_command to be no
end

test "ps2-keyboard-irq: bounded fullwidth normalization resists huge and multibyte inputs"
    import SimPs2Keyboard
    set wide_chunks to []
    repeat 5000 times
        set wide_chunks to push(wide_chunks, "\uff41")
    end
    set wide to join(wide_chunks, "")
    expect length(wide) to be 5000
    set norm to SimPs2Keyboard.pk_queue_text_normalize(wide, PS2_QUEUE_ENTRY_CAP)
    expect norm.segments to be ["aaaaaaaaaaaaaaaa"]
    expect norm.dropped to be 14942
    expect norm.normalized to be yes
    set folded to SimPs2Keyboard.pk_text_fold_fullwidth(wide)
    expect folded.changed to be yes
    expect length(folded.text) to be 5000

    set cjk_chunks to []
    repeat 5000 times
        set cjk_chunks to push(cjk_chunks, "\u4e2d")
    end
    set cjk to join(cjk_chunks, "")
    set cjk_norm to SimPs2Keyboard.pk_queue_text_normalize(cjk, PS2_QUEUE_ENTRY_CAP)
    expect length(cjk_norm.segments) to be 1
    expect length(cjk_norm.segments[0]) to be 5
    expect length(bytes_from_text(cjk_norm.segments[0])) <= PS2_QUEUE_ENTRY_CAP to be yes
    expect cjk_norm.dropped to be 14985
    expect cjk_norm.normalized to be no
end

test "ps2-keyboard-irq: self-test checksum token rejects forged and mismatched controller state"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set selftest to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_SELF_TEST)
    set attested to selftest.controller
    expect attested.self_test_token > 0 to be yes
    expect attested.self_test_token is not SimPs2Keyboard.pk_attest_mix(attested.self_test_seq) to be yes
    expect SimPs2Keyboard.pk_controller_attested(attested) to be yes
    set forged to attested
    set forged.self_test_token to SimPs2Keyboard.pk_attest_mix(attested.self_test_seq)
    expect SimPs2Keyboard.pk_controller_attested(forged) to be no
    set badseq to attested
    set badseq.self_test_seq to attested.self_test_seq + 1
    expect SimPs2Keyboard.pk_controller_attested(badseq) to be no
end
test "ps2-keyboard-irq: raw deliver and raw send byte bypass the init gate but reject bad bytes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    expect kbd.init to be no
    set gated to SimPs2Keyboard.keyboard_gate_send(kbd, 28)
    expect gated.ok to be no
    expect gated.reason to be "bad_state"
    set raw to SimPs2Keyboard.keyboard_raw_deliver(kbd, 28)
    expect raw.ok to be yes
    expect raw.value to be 28
    expect raw.irq to be 0
    expect raw.reason to be "ok"
    expect SimPs2Keyboard.controller_pending_output(raw.keyboard.controller) to be 1
    expect length(raw.keyboard.inbox) to be 0
    set queued to SimPs2Keyboard.keyboard_raw_deliver(raw.keyboard, 50)
    expect queued.ok to be yes
    expect queued.reason to be "queued"
    expect queued.value to be 50
    expect length(queued.keyboard.inbox) to be 1
    expect queued.keyboard.inbox[0] to be 50
    set bad to SimPs2Keyboard.keyboard_raw_deliver(queued.keyboard, -1)
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.value to be 0
    expect bad.keyboard.dropped to be 1
    set nil_kbd to SimPs2Keyboard.keyboard_raw_deliver(nothing, 28)
    expect nil_kbd.ok to be no
    expect nil_kbd.reason to be "bad_state"
    expect nil_kbd.value to be 0
    expect nil_kbd.keyboard.kind to be "ps2-keyboard"
    expect nil_kbd.keyboard.bad_state to be yes
    set alias to SimPs2Keyboard.keyboard_raw_send_byte(SimPs2Keyboard.keyboard_new(), 50)
    expect alias.ok to be yes
    expect alias.value to be 50
    expect alias.reason to be "ok"
    expect alias.keyboard.init to be no
end
test "ps2-keyboard-irq: raw send bytes rejects non-list payloads and accounts partial drops"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set bad to SimPs2Keyboard.keyboard_raw_send_bytes(kbd, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_bytes"
    expect bad.dropped to be 1
    expect bad.keyboard.dropped to be 1
    expect length(bad.sent) to be 0
    expect length(bad.results) to be 0
    expect bad.irq to be 0
    set scalar to SimPs2Keyboard.keyboard_raw_send_bytes(bad.keyboard, 28)
    expect scalar.ok to be no
    expect scalar.reason to be "bad_bytes"
    expect scalar.keyboard.dropped to be 2
    set mixed to SimPs2Keyboard.keyboard_raw_send_bytes(scalar.keyboard, [28, -1, 50])
    expect mixed.ok to be no
    expect mixed.reason to be "dropped"
    expect mixed.dropped to be 1
    expect length(mixed.sent) to be 2
    expect mixed.sent[0] to be 28
    expect mixed.sent[1] to be 50
    expect length(mixed.results) to be 3
    expect mixed.results[1].ok to be no
    expect mixed.results[1].reason to be "bad_byte"
    expect mixed.results[2].reason to be "queued"
    expect mixed.keyboard.dropped to be 3
    set live to SimPs2Keyboard.keyboard_new()
    set disabled to SimPs2Keyboard.controller_command(live.controller, PS2_CMD_DISABLE_KBD)
    set blocked to live
    set blocked.controller to disabled.controller
    set refused to SimPs2Keyboard.keyboard_raw_send_bytes(blocked, [28, 50])
    expect refused.ok to be no
    expect refused.reason to be "dropped"
    expect refused.dropped to be 2
    expect refused.results[0].reason to be "keyboard_disabled"
    expect refused.results[1].reason to be "keyboard_disabled"
    expect length(refused.sent) to be 0
end
test "ps2-keyboard-irq: raw irq drains output and queued inbox without init gating"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set first to SimPs2Keyboard.keyboard_raw_deliver(kbd, 28)
    set second to SimPs2Keyboard.keyboard_raw_deliver(first.keyboard, 50)
    expect length(second.keyboard.inbox) to be 1
    set serviced to SimPs2Keyboard.keyboard_raw_irq(second.keyboard)
    expect serviced.ok to be yes
    expect serviced.count to be 2
    expect serviced.text to be "ab"
    expect serviced.events[0].name to be "a"
    expect serviced.events[1].name to be "b"
    expect serviced.keyboard.handled to be 1
    expect serviced.keyboard.init to be no
    expect length(serviced.keyboard.inbox) to be 0
    expect SimPs2Keyboard.controller_pending_output(serviced.keyboard.controller) to be 0
    set empty to SimPs2Keyboard.keyboard_raw_irq(nothing)
    expect empty.ok to be no
    expect empty.reason to be "bad_state"
    expect empty.count to be 0
    expect empty.text to be ""
    expect empty.keyboard.kind to be "ps2-keyboard"
    expect empty.keyboard.bad_state to be yes
    set poisoned to SimPs2Keyboard.keyboard_raw_deliver(SimPs2Keyboard.keyboard_new(), 28)
    set poisoned_kbd to poisoned.keyboard
    set poisoned_kbd.bad_state to yes
    set refused to SimPs2Keyboard.keyboard_raw_irq(poisoned_kbd)
    expect refused.ok to be no
    expect refused.reason to be "bad_controller_state"
    expect refused.count to be 0
    expect length(refused.keyboard.inbox) to be 0
    expect SimPs2Keyboard.controller_pending_output(refused.keyboard.controller) to be 0
end

test "ps2-keyboard-irq: read_char consumes one multi-byte codepoint and preserves remainder"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["\u00e9\u4e2d", "a"]
    set first to SimPs2Keyboard.keyboard_read_char(kbd)
    expect first.ok to be yes
    expect first.text to be "\u00e9"
    expect first.newline to be no
    expect first.keyboard.queue[0] to be "\u4e2d"
    expect first.keyboard.queue[1] to be "a"
    expect first.keyboard.queue_index to be 0
    expect first.keyboard.reads to be 1
    set second to SimPs2Keyboard.keyboard_read_char(first.keyboard)
    expect second.ok to be yes
    expect second.text to be "\u4e2d"
    expect second.keyboard.queue to be ["a"]
    set third to SimPs2Keyboard.keyboard_read_char(second.keyboard)
    expect third.ok to be yes
    expect third.text to be "a"
    expect third.keyboard.queue to be []
end

test "ps2-keyboard-irq: newline in typed buffer stays sealed and readable"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set s1 to SimPs2Keyboard.keyboard_gate_send(kbd, 28)
    expect s1.ok to be yes
    set s2 to SimPs2Keyboard.keyboard_gate_send(s1.keyboard, 90)
    expect s2.ok to be yes
    set irq to SimPs2Keyboard.keyboard_gate_irq(s2.keyboard)
    expect irq.ok to be yes
    expect irq.text to be "a\n"
    expect irq.keyboard.typed to be "a\n"
    expect irq.keyboard.typed_verified to be "a\n"
    expect irq.keyboard.typed_chars to be 2
    expect irq.keyboard.typed_bytes to be 2
    expect irq.keyboard.typed_ascii to be yes
    set stats to SimPs2Keyboard.keyboard_stats(irq.keyboard)
    expect stats.typed to be "a\n"
    expect stats.typed_bytes to be 2
    set line to SimPs2Keyboard.keyboard_gate_read_line(irq.keyboard)
    expect line.ok to be yes
    expect line.text to be "a\n"
    expect line.truncated to be no
    expect line.keyboard.queue to be []
end

test "ps2-keyboard-irq: machine read_line propagates truncated flag for damaged entries"
    import SimPs2Keyboard
    set machine to SimPs2Keyboard.keyboard_machine_new()
    set kbd to machine.keyboard
    set kbd.queue to [bytes_text([97, 1, 98, 10])]
    set machine.keyboard to kbd
    set line to SimPs2Keyboard.keyboard_machine_read_line(machine)
    expect line.ok to be yes
    expect line.truncated to be yes
    expect line.text to be "ab\n"
    expect line.keyboard.queue to be []
    set machine2 to SimPs2Keyboard.keyboard_machine_new()
    set kbd2 to machine2.keyboard
    set kbd2.queue to [42, "x\n"]
    set machine2.keyboard to kbd2
    set line2 to SimPs2Keyboard.keyboard_machine_read_line(machine2)
    expect line2.ok to be yes
    expect line2.truncated to be yes
    expect line2.text to be "x\n"
end

test "ps2-keyboard-irq: fixed-iteration count comparison probes every bit for equal and unequal counts"
    import SimPs2Keyboard
    set equal_probe to SimPs2Keyboard.pk_count_eq_ct_probe(12345, 12345)
    expect equal_probe.equal to be yes
    expect equal_probe.probes to be PS2_BIT_INDEX_MAX + 1
    set diff_probe to SimPs2Keyboard.pk_count_eq_ct_probe(12345, 12344)
    expect diff_probe.equal to be no
    expect diff_probe.probes to be PS2_BIT_INDEX_MAX + 1
    set edge_probe to SimPs2Keyboard.pk_count_eq_ct_probe(0, PS2_MASK_CAP)
    expect edge_probe.equal to be no
    expect edge_probe.probes to be PS2_BIT_INDEX_MAX + 1
    expect SimPs2Keyboard.pk_count_eq_scan(PS2_MASK_CAP, PS2_MASK_CAP) to be yes
    expect SimPs2Keyboard.pk_count_eq_scan(PS2_MASK_CAP, PS2_MASK_CAP - 1) to be no
end

test "ps2-keyboard-irq: queue trimming and admission never re-deliver consumed input"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to ["consumed"]
    repeat PS2_QUEUE_CAP times
        set q to push(q, "a")
    end
    set kbd.queue to q
    set kbd.queue_index to 1
    set trimmed to SimPs2Keyboard.pk_keyboard_sane_core(kbd)
    expect length(trimmed.queue) to be PS2_QUEUE_CAP
    expect trimmed.queue_index to be 0
    expect trimmed.queue[0] to be "a"
    expect trimmed.dropped > 0 to be yes
    set i to 0
    set saw_consumed to no
    while i < length(trimmed.queue)
        if trimmed.queue[i] is "consumed" then
            set saw_consumed to yes
        end
        set i to i + 1
    end
    expect saw_consumed to be no

    set full to SimPs2Keyboard.keyboard_new()
    set fq to ["consumed"]
    repeat PS2_QUEUE_CAP - 1 times
        set fq to push(fq, "a")
    end
    set full.queue to fq
    set full.queue_index to 1
    set admitted to SimPs2Keyboard.pk_queue_admit(full, "b")
    expect admitted.ok to be yes
    expect length(admitted.keyboard.queue) to be PS2_QUEUE_CAP
    expect admitted.keyboard.queue_index to be 0
    expect admitted.keyboard.queue[length(admitted.keyboard.queue) - 1] to be "b"
    set j to 0
    set saw_consumed2 to no
    while j < length(admitted.keyboard.queue)
        if admitted.keyboard.queue[j] is "consumed" then
            set saw_consumed2 to yes
        end
        set j to j + 1
    end
    expect saw_consumed2 to be no
end

test "ps2-keyboard-irq: strict byte and attest mix validation rejects malformed numerics and huge inputs"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_attest_mix(1) to be 141
    expect SimPs2Keyboard.pk_attest_mix(0) to be 0
    expect SimPs2Keyboard.pk_attest_mix(-1) to be 0
    expect SimPs2Keyboard.pk_attest_mix(1.5) to be 0
    expect SimPs2Keyboard.pk_attest_mix(nothing) to be 0
    expect SimPs2Keyboard.pk_attest_mix("1") to be 0
    expect SimPs2Keyboard.pk_attest_mix(1000000000000000000000000000000000000) to be 0
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, 255])) to be 2
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, -1])) to be 0
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, 1.5])) to be 0
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, 256])) to be 0
    expect length(SimPs2Keyboard.pk_bytes_from_ints(nothing)) to be 0
end

test "ps2-keyboard-irq: attestation gates reject tampered decode send and irq paths"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ok_decode to SimPs2Keyboard.keyboard_decode(healthy, 28)
    expect ok_decode.ok to be yes
    expect ok_decode.text to be "a"
    set unattested to healthy
    set unattested.attested to no
    set d1 to SimPs2Keyboard.keyboard_decode(unattested, 28)
    expect d1.ok to be no
    expect d1.reason to be "bad_state"
    expect d1.text to be ""
    expect d1.keyboard.dropped >= 1 to be yes
    set s1 to SimPs2Keyboard.keyboard_send(unattested, 28)
    expect s1.ok to be no
    expect s1.reason to be "bad_state"
    expect s1.keyboard.dropped >= 1 to be yes
    set sb1 to SimPs2Keyboard.keyboard_send_bytes(unattested, [28, 50])
    expect sb1.ok to be no
    expect sb1.reason to be "bad_state"
    expect length(sb1.sent) to be 0
    set i1 to SimPs2Keyboard.keyboard_irq(unattested)
    expect i1.ok to be no
    expect i1.reason to be "bad_state"
    expect i1.count to be 0
    set bad_token to healthy
    set bad_token.attest_token to healthy.attest_token + 1
    expect SimPs2Keyboard.keyboard_decode(bad_token, 28).ok to be no
    expect SimPs2Keyboard.keyboard_send(bad_token, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_irq(bad_token).reason to be "bad_state"
    set bad_seq to healthy
    set bad_ctrl to bad_seq.controller
    set bad_ctrl.self_test_seq to bad_ctrl.self_test_seq + 1
    set bad_seq.controller to bad_ctrl
    expect SimPs2Keyboard.keyboard_decode(bad_seq, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_send_bytes(bad_seq, [28]).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_irq(bad_seq).reason to be "bad_state"
    set closed to healthy
    set closed.failed_closed to yes
    set closed_decode to SimPs2Keyboard.keyboard_decode(closed, 28)
    expect closed_decode.ok to be no
    expect closed_decode.reason to be "fail_closed"
    expect SimPs2Keyboard.keyboard_send(closed, 28).reason to be "fail_closed"
    expect SimPs2Keyboard.keyboard_irq(closed).reason to be "fail_closed"
end

test "ps2-keyboard-irq: copy-on-write rollback and poisoned queues stay isolated and bounded"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set original_bytes to kbd.bytes
    set original_queue to length(kbd.queue)
    set original_dropped to kbd.dropped
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be yes
    expect decoded.text to be "a"
    expect length(decoded.keyboard.queue) to be 1
    expect kbd.bytes to be original_bytes
    expect length(kbd.queue) to be original_queue
    expect kbd.dropped to be original_dropped
    set malformed to {kind: "not-a-keyboard"}
    set rejected to SimPs2Keyboard.keyboard_decode(malformed, 28)
    expect rejected.ok to be no
    expect malformed.kind to be "not-a-keyboard"
    set poisoned to SimPs2Keyboard.keyboard_new()
    set pqueue to []
    repeat PS2_QUEUE_CAP times
        set pqueue to push(pqueue, "a\u0001\nb")
    end
    set poisoned.queue to pqueue
    set poisoned.queue_index to 0
    expect length(poisoned.queue) to be PS2_QUEUE_CAP
    set first_read to SimPs2Keyboard.keyboard_read_char(poisoned)
    expect first_read.ok to be yes
    expect first_read.text to be "a"
    expect length(first_read.keyboard.queue) <= PS2_QUEUE_CAP to be yes
    expect first_read.keyboard.dropped > 0 to be yes
    set again to SimPs2Keyboard.pk_keyboard_queue_entries_sane(first_read.keyboard)
    expect length(again.queue) <= PS2_QUEUE_CAP to be yes
    expect again.dropped >= first_read.keyboard.dropped to be yes
    set i to 0
    while i < length(again.queue)
        expect is_text(again.queue[i]) to be yes
        expect SimPs2Keyboard.pk_queue_entry_clean(again.queue[i]) to be yes
        set i to i + 1
    end
end

test "ps2-keyboard-irq: repeated decode and send on prefilled state stays linear and bounded"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set prefill to []
    repeat PS2_QUEUE_CAP times
        set prefill to push(prefill, "x\u0001")
    end
    set prefill_kbd to kbd
    set prefill_kbd.queue to prefill
    set kbd to prefill_kbd
    set i to 0
    while i < 24
        set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
        expect decoded.ok to be yes
        expect length(decoded.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(decoded.keyboard.events) <= PS2_EVENT_CAP to be yes
        expect length(decoded.keyboard.inbox) <= PS2_KBD_INBOX_CAP to be yes
        expect length(decoded.keyboard.typed) <= PS2_TYPED_CAP to be yes
        set kbd to decoded.keyboard
        set i to i + 1
    end
    expect kbd.bytes >= 24 to be yes
    expect kbd.bytes <= PS2_MASK_CAP to be yes
    set j to 0
    while j < 12
        set sent to SimPs2Keyboard.keyboard_send_bytes(kbd, [28, 50])
        expect sent.ok to be yes
        expect length(sent.sent) <= 2 to be yes
        expect length(sent.keyboard.inbox) <= PS2_KBD_INBOX_CAP to be yes
        set kbd to sent.keyboard
        set j to j + 1
    end
    expect length(kbd.queue) <= PS2_QUEUE_CAP to be yes
    expect length(kbd.events) <= PS2_EVENT_CAP to be yes
    expect length(kbd.inbox) <= PS2_KBD_INBOX_CAP to be yes
    set drained to SimPs2Keyboard.keyboard_irq(kbd)
    expect drained.ok to be yes
    expect drained.count >= 0 to be yes
    expect length(drained.keyboard.queue) <= PS2_QUEUE_CAP to be yes
    expect length(drained.keyboard.events) <= PS2_EVENT_CAP to be yes
end

test "ps2-keyboard-irq: zero and malformed caps fail closed and byte helpers reject out-of-range inputs"
    import SimPs2Keyboard
    set zero_norm to SimPs2Keyboard.pk_queue_text_normalize("abc", 0)
    expect zero_norm.segments to be [""]
    expect zero_norm.dropped to be 3
    expect zero_norm.truncated to be yes
    expect SimPs2Keyboard.pk_queue_text_normalize("abc", -1).segments to be [""]
    expect SimPs2Keyboard.pk_queue_text_normalize("abc", 1.5).segments to be [""]
    expect SimPs2Keyboard.pk_queue_text_normalize("abc", nothing).segments to be [""]
    expect SimPs2Keyboard.pk_queue_text_normalize("abc", "3").dropped to be 3
    expect SimPs2Keyboard.pk_queue_text_normalize("", 0).dropped to be 0
    expect SimPs2Keyboard.pk_queue_text_normalize("", 0).truncated to be no
    set zero_scrub to SimPs2Keyboard.pk_scrub_text("éé", 0)
    expect zero_scrub.text to be ""
    expect zero_scrub.dropped to be 4
    expect SimPs2Keyboard.pk_scrub_text("abc", -5).text to be ""
    expect SimPs2Keyboard.pk_scrub_text("abc", 1.5).text to be ""
    expect SimPs2Keyboard.pk_scrub_text("abc", nothing).dropped to be 3
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", 0) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", -1) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", 1.5) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", nothing) to be ""
    expect SimPs2Keyboard.pk_text_within_bytes("", 0) to be yes
    expect SimPs2Keyboard.pk_text_within_bytes("a", 0) to be no
    expect SimPs2Keyboard.pk_clamped_index(5, nothing) to be 0
    expect SimPs2Keyboard.pk_clamped_index(5, -2) to be 0
    expect SimPs2Keyboard.pk_clamped_index(5, 2.5) to be 0
    expect SimPs2Keyboard.pk_clamped_index(5, "3") to be 0
    expect SimPs2Keyboard.pk_clamped_index(5, 3) to be 3
    expect SimPs2Keyboard.pk_byte_xor(255, 255) to be 0
    expect SimPs2Keyboard.pk_byte_xor(1, 2) to be 3
    expect SimPs2Keyboard.pk_byte_xor(256, 1) to be 0
    expect SimPs2Keyboard.pk_byte_xor(-1, 1) to be 0
    expect SimPs2Keyboard.pk_byte_xor(1.5, 1) to be 0
    expect SimPs2Keyboard.pk_byte_xor("1", 1) to be 0
    expect SimPs2Keyboard.pk_byte_xor(1, nothing) to be 0
    set seed_block to []
    repeat 256 times
        set seed_block to push(seed_block, 0)
    end
    set too_big_ints to []
    while length(too_big_ints) <= PS2_CHECKSUM_MSG_CAP
        set block_i to 0
        while block_i < length(seed_block) and length(too_big_ints) <= PS2_CHECKSUM_MSG_CAP
            set too_big_ints to push(too_big_ints, seed_block[block_i])
            set block_i to block_i + 1
        end
    end
    expect length(too_big_ints) to be PS2_CHECKSUM_MSG_CAP + 1
    expect length(SimPs2Keyboard.pk_bytes_from_ints(too_big_ints)) to be 0
    expect length(SimPs2Keyboard.pk_bytes_from_ints(too_big_ints)) to be 0
    expect SimPs2Keyboard.pk_bytes_from_ints([0, 255]) is not nothing to be yes
    set over_probe to SimPs2Keyboard.pk_count_eq_ct_probe("bad", 1)
    expect over_probe.equal to be no
    expect over_probe.probes to be PS2_BIT_INDEX_MAX + 1
    set neg_probe to SimPs2Keyboard.pk_count_eq_ct_probe(-1, 1)
    expect neg_probe.equal to be no
    expect neg_probe.probes to be PS2_BIT_INDEX_MAX + 1
end
test "ps2-keyboard-irq: unicode byte caps ASCII detection and control smuggling are exact"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_text_is_ascii("") to be yes
    expect SimPs2Keyboard.pk_text_is_ascii("safe ascii 123") to be yes
    expect SimPs2Keyboard.pk_text_is_ascii("é") to be no
    expect SimPs2Keyboard.pk_text_is_ascii("日") to be no
    expect SimPs2Keyboard.pk_text_is_ascii("😀") to be no
    expect SimPs2Keyboard.pk_text_is_ascii("aé") to be no
    expect SimPs2Keyboard.pk_text_is_ascii("\u0085") to be no
    expect SimPs2Keyboard.pk_cap_text_bytes("😀", 3) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("😀", 4) to be "😀"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀", 4) to be "a"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀", 5) to be "a😀"
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", 3) to be "é"
    expect SimPs2Keyboard.pk_cap_text_bytes("éé", 4) to be "éé"
    expect length(bytes_from_text(SimPs2Keyboard.pk_cap_text_bytes("a😀é", 5))) to be 5
    set norm_cjk to SimPs2Keyboard.pk_queue_text_normalize("éééé", 7)
    expect norm_cjk.segments to be ["ééé"]
    expect length(bytes_from_text(norm_cjk.segments[0])) to be 6
    expect norm_cjk.dropped to be 2
    expect norm_cjk.truncated to be yes
    set norm_zero_uni to SimPs2Keyboard.pk_queue_text_normalize("éé", 0)
    expect norm_zero_uni.segments to be [""]
    expect norm_zero_uni.dropped to be 4
    expect norm_zero_uni.truncated to be yes
    set scrub_uni to SimPs2Keyboard.pk_scrub_text("a😀é", 5)
    expect scrub_uni.text to be "a😀"
    expect scrub_uni.dropped to be 2
    set scrub_ctl to SimPs2Keyboard.pk_scrub_text("a\u0085b\u202ec\u009b", 32)
    expect scrub_ctl.text to be "abc"
    expect scrub_ctl.dropped to be 3
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u0085") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\u009b") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("\ufffd") to be yes
    expect SimPs2Keyboard.pk_char_has_unsafe_control("😀") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("a😀b") to be yes
    expect SimPs2Keyboard.pk_queue_entry_clean("a\u0085b") to be no
    set straddle_kbd to SimPs2Keyboard.keyboard_new()
    set straddle_typed to "a"
    repeat 16 times
        set straddle_typed to straddle_typed + straddle_typed
    end
    set straddle_typed to text.slice(straddle_typed, 0, PS2_TYPED_CAP - 3)
    set straddle_bytes to length(bytes_from_text(straddle_typed))
    expect straddle_bytes to be PS2_TYPED_CAP - 3
    set straddle_kbd.typed to straddle_typed
    set straddle_kbd.typed_chars to length(straddle_typed)
    set straddle_kbd.typed_bytes to straddle_bytes
    set straddle_kbd.typed_ascii to yes
    set straddle_kbd.typed_verified to straddle_typed
    set straddle_kbd.typed_verified_bytes to straddle_bytes
    set straddle_kbd.typed_verified_ascii to yes
    set appended_emoji to SimPs2Keyboard.pk_typed_append(straddle_kbd, "😀")
    expect appended_emoji.typed to be straddle_typed
    expect appended_emoji.typed_bytes to be straddle_bytes
    expect appended_emoji.typed_chars to be length(straddle_typed)
    expect appended_emoji.overflow to be 4
end
test "ps2-keyboard-irq: randomized decoder streams agree with batched replay and keep invariants"
    import SimPs2Keyboard
    set seeds to [1, 17, 911, 4242]
    set seed_i to 0
    while seed_i < length(seeds)
        set seed to seeds[seed_i]
        set base to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
        set serial_kbd to base
        set stream to []
        set serial_events to []
        set prev_makes to serial_kbd.makes
        set prev_breaks to serial_kbd.breaks
        set prev_bytes to serial_kbd.bytes
        set step to 0
        while step < 16
            set seed to (seed * 1664525 + 1013904223) % 2147483648
            set pick to seed % 16
            set byte to seed % 256
            if pick is 0 then
                set byte to 224
            end
            if pick is 1 then
                set byte to 240
            end
            if pick is 2 then
                set byte to 225
            end
            if pick is 3 then
                set byte to 28
            end
            if pick is 4 then
                set byte to 18
            end
            if pick is 5 then
                set byte to 88
            end
            if pick is 6 then
                set byte to 20
            end
            if pick is 7 then
                set byte to 224
            end
            set stream to push(stream, byte)
            set decoded to SimPs2Keyboard.keyboard_decode(serial_kbd, byte)
            expect decoded.ok to be yes
            set serial_kbd to decoded.keyboard
            set ev_i to 0
            while ev_i < length(decoded.events)
                set serial_events to push(serial_events, decoded.events[ev_i])
                set ev_i to ev_i + 1
            end
            expect serial_kbd.makes >= prev_makes to be yes
            expect serial_kbd.breaks >= prev_breaks to be yes
            expect serial_kbd.bytes >= prev_bytes to be yes
            set prev_makes to serial_kbd.makes
            set prev_breaks to serial_kbd.breaks
            set prev_bytes to serial_kbd.bytes
            if serial_kbd.extended is yes then
                expect serial_kbd.extended to be yes
            else
                expect serial_kbd.extended to be no
            end
            if serial_kbd.break_pending is yes then
                expect serial_kbd.break_pending to be yes
            else
                expect serial_kbd.break_pending to be no
            end
            expect serial_kbd.pause_remaining >= 0 to be yes
            expect serial_kbd.pause_remaining <= PS2_PAUSE_CAP to be yes
            expect length(serial_kbd.queue) <= PS2_QUEUE_CAP to be yes
            expect length(serial_kbd.events) <= PS2_EVENT_CAP to be yes
            expect length(serial_kbd.typed) <= PS2_TYPED_CAP to be yes
            expect length(bytes_from_text(serial_kbd.typed)) to be serial_kbd.typed_bytes
            expect serial_kbd.typed_chars to be length(serial_kbd.typed)
            if serial_kbd.typed_ascii is yes then
                expect SimPs2Keyboard.pk_text_is_ascii(serial_kbd.typed) to be yes
            end
            if serial_kbd.left_shift is yes or serial_kbd.right_shift is yes then
                expect serial_kbd.shift to be yes
            else
                expect serial_kbd.shift to be no
            end
            if serial_kbd.left_ctrl is yes or serial_kbd.right_ctrl is yes then
                expect serial_kbd.ctrl to be yes
            else
                expect serial_kbd.ctrl to be no
            end
            if serial_kbd.left_alt is yes or serial_kbd.right_alt is yes then
                expect serial_kbd.alt to be yes
            else
                expect serial_kbd.alt to be no
            end
            set step to step + 1
        end
        set batch to SimPs2Keyboard.pk_decode_replay(base, stream)
        expect batch.ok to be yes
        set batch_kbd to batch.keyboard
        expect length(batch.events) to be length(serial_events)
        set ce_i to 0
        while ce_i < length(serial_events)
            expect batch.events[ce_i].name to be serial_events[ce_i].name
            expect batch.events[ce_i].raw to be serial_events[ce_i].raw
            expect batch.events[ce_i].pressed to be serial_events[ce_i].pressed
            expect batch.events[ce_i].text to be serial_events[ce_i].text
            set ce_i to ce_i + 1
        end
        expect batch_kbd.typed to be serial_kbd.typed
        expect batch_kbd.typed_bytes to be serial_kbd.typed_bytes
        expect batch_kbd.typed_chars to be serial_kbd.typed_chars
        expect batch_kbd.typed_ascii to be serial_kbd.typed_ascii
        expect batch_kbd.queue to be serial_kbd.queue
        expect batch_kbd.queue_index to be serial_kbd.queue_index
        expect batch_kbd.pressed to be serial_kbd.pressed
        expect batch_kbd.makes to be serial_kbd.makes
        expect batch_kbd.breaks to be serial_kbd.breaks
        expect batch_kbd.bytes to be serial_kbd.bytes
        expect batch_kbd.unknown to be serial_kbd.unknown
        expect batch_kbd.extended to be serial_kbd.extended
        expect batch_kbd.break_pending to be serial_kbd.break_pending
        expect batch_kbd.pause_remaining to be serial_kbd.pause_remaining
        expect batch_kbd.pause_expected to be serial_kbd.pause_expected
        expect batch_kbd.pause_buffer to be serial_kbd.pause_buffer
        expect batch_kbd.shift to be serial_kbd.shift
        expect batch_kbd.ctrl to be serial_kbd.ctrl
        expect batch_kbd.alt to be serial_kbd.alt
        expect batch_kbd.left_shift to be serial_kbd.left_shift
        expect batch_kbd.right_shift to be serial_kbd.right_shift
        expect batch_kbd.left_ctrl to be serial_kbd.left_ctrl
        expect batch_kbd.right_ctrl to be serial_kbd.right_ctrl
        expect batch_kbd.left_alt to be serial_kbd.left_alt
        expect batch_kbd.right_alt to be serial_kbd.right_alt
        expect batch_kbd.caps to be serial_kbd.caps
        expect batch_kbd.num to be serial_kbd.num
        expect batch_kbd.scroll to be serial_kbd.scroll
        set seed_i to seed_i + 1
    end
end

test "ps2-keyboard-irq: read_char consumes one UTF-8 code point and preserves remaining bytes"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["é日😀x", "\n"]
    set r1 to SimPs2Keyboard.keyboard_read_char(kbd)
    expect r1.ok to be yes
    expect r1.text to be "é"
    expect length(bytes_from_text(r1.text)) to be 2
    expect r1.keyboard.queue[0] to be "日😀x"
    expect r1.keyboard.queue_index to be 0
    set r2 to SimPs2Keyboard.keyboard_read_char(r1.keyboard)
    expect r2.ok to be yes
    expect r2.text to be "日"
    expect length(bytes_from_text(r2.text)) to be 3
    expect r2.keyboard.queue[0] to be "😀x"
    set r3 to SimPs2Keyboard.keyboard_read_char(r2.keyboard)
    expect r3.ok to be yes
    expect r3.text to be "😀"
    expect length(bytes_from_text(r3.text)) to be 4
    expect r3.keyboard.queue[0] to be "x"
    set r4 to SimPs2Keyboard.keyboard_read_char(r3.keyboard)
    expect r4.ok to be yes
    expect r4.text to be "x"
    expect r4.keyboard.queue[0] to be "\n"
    set r5 to SimPs2Keyboard.keyboard_read_char(r4.keyboard)
    expect r5.ok to be yes
    expect r5.text to be "\n"
    expect r5.newline to be yes
    expect r5.keyboard.reads to be 5
    expect r5.keyboard.dropped to be 0
    set only to SimPs2Keyboard.keyboard_new()
    set only.queue to ["é"]
    set drained to SimPs2Keyboard.keyboard_read_char(only)
    expect drained.text to be "é"
    expect SimPs2Keyboard.keyboard_read_char(drained.keyboard).reason to be "empty"
end
test "ps2-keyboard-irq: read_line accounts UTF-8 bytes and never splits a multibyte code point"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["é日", "😀\n"]
    set line to SimPs2Keyboard.keyboard_read_line(kbd)
    expect line.ok to be yes
    expect line.text to be "é日😀\n"
    expect length(bytes_from_text(line.text)) to be 10
    expect line.truncated to be no
    expect line.keyboard.dropped to be 0
    expect length(line.keyboard.queue) to be 0
    set long_kbd to SimPs2Keyboard.keyboard_new()
    set chunk to ""
    repeat 40 times
        set chunk to chunk + "é"
    end
    set long_kbd.queue to [chunk, "\n"]
    set clipped to SimPs2Keyboard.keyboard_read_line(long_kbd)
    expect clipped.ok to be yes
    expect clipped.truncated to be yes
    expect length(bytes_from_text(clipped.text)) <= PS2_QUEUE_CAP to be yes
    expect length(bytes_from_text(clipped.text)) to be PS2_QUEUE_ENTRY_CAP + 1
    expect clipped.text to be "éééééééé\n"
    expect clipped.keyboard.dropped >= 1 to be yes
    set probe to text.slice(clipped.text, 0, PS2_QUEUE_ENTRY_CAP / 2)
    expect length(bytes_from_text(probe)) to be PS2_QUEUE_ENTRY_CAP
    expect SimPs2Keyboard.pk_queue_entry_clean(probe) to be yes
    set raw_kbd to SimPs2Keyboard.keyboard_new()
    set raw_kbd.queue to ["é日😀\n"]
    set raw_line to SimPs2Keyboard.keyboard_read_line(raw_kbd)
    expect raw_line.text to be "é日😀\n"
    expect raw_line.keyboard.dropped to be 0
end
test "ps2-keyboard-irq: queue sanitizer preserves multibyte entries and aligns empty-entry semantics"
    import SimPs2Keyboard
    set norm to SimPs2Keyboard.pk_queue_text_normalize("é日😀", PS2_QUEUE_ENTRY_CAP)
    expect norm.segments to be ["é日😀"]
    expect norm.dropped to be 0
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["é日😀", "a\u0001b", "\u0001", "\n"]
    set cleaned to SimPs2Keyboard.pk_keyboard_queue_entries_sane(kbd)
    expect cleaned.queue[0] to be "é日😀"
    expect cleaned.queue[1] to be "ab"
    expect SimPs2Keyboard.pk_queue_entry_clean(cleaned.queue[0]) to be yes
    expect SimPs2Keyboard.pk_queue_entry_clean("") to be yes
    set empty_kbd to SimPs2Keyboard.keyboard_new()
    set empty_kbd.queue to ["\u0001", "é"]
    set skipped to SimPs2Keyboard.keyboard_read_char(empty_kbd)
    expect skipped.ok to be no
    expect skipped.reason to be "empty_entry"
    expect skipped.keyboard.dropped to be 1
    set next to SimPs2Keyboard.keyboard_read_char(skipped.keyboard)
    expect next.ok to be yes
    expect next.text to be "é"
    expect next.keyboard.dropped to be 1
    set padded to SimPs2Keyboard.keyboard_new()
    set padded.queue to ["xé日"]
    set first to SimPs2Keyboard.keyboard_read_char(padded)
    expect first.text to be "x"
    expect first.keyboard.queue[0] to be "é日"
    set second to SimPs2Keyboard.keyboard_read_char(first.keyboard)
    expect second.text to be "é"
    expect second.keyboard.queue[0] to be "日"
end
test "ps2-keyboard-irq: stats clone deep-copies mutable list fields"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b"]
    set kbd.events to [{code: 28, name: "a"}]
    set kbd.inbox to [28]
    set kbd.pressed to ["a"]
    set kbd.pause_expected to [28, 90]
    set kbd.pause_buffer to [28]
    set kbd.pause_seq to [28, 90]
    set ctrl_copy to SimPs2Keyboard.pk_controller_copy(kbd.controller)
    expect ctrl_copy.out to be []
    expect ctrl_copy.response_flags to be []
    set copy to SimPs2Keyboard.pk_keyboard_copy(kbd)
    expect copy.queue to be ["a", "b"]
    expect copy.events to be kbd.events
    expect copy.inbox to be [28]
    expect copy.pressed to be ["a"]
    expect copy.pause_expected to be [28, 90]
    expect copy.pause_buffer to be [28]
    expect copy.pause_seq to be [28, 90]
    expect copy.set2_names to be kbd.set2_names
    set replaced to SimPs2Keyboard.pk_list_set(copy.queue, 0, "z")
    expect kbd.queue[0] to be "a"
    expect copy.queue[0] to be "a"
    set mutated to SimPs2Keyboard.pk_list_set(kbd.queue, 0, "q")
    expect copy.queue[0] to be "a"
    set stats to SimPs2Keyboard.keyboard_stats(kbd)
    expect stats.queued to be 2
    expect stats.events to be 1
    expect stats.inbox to be 1
    expect stats.pressed to be 1
    expect kbd.queue to be ["a", "b"]
    expect length(kbd.events) to be 1
    expect kbd.pause_expected to be [28, 90]
end
test "ps2-keyboard-irq: controller write_config derives aux_enabled from config bits"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set cmd to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    expect cmd.ok to be yes
    set wr to SimPs2Keyboard.controller_write_data(cmd.controller, 2)
    expect wr.ok to be yes
    expect wr.reason to be "write_config"
    expect wr.controller.config to be 2
    expect wr.controller.aux_enabled to be yes
    expect SimPs2Keyboard.pk_controller_fast_ok(wr.controller) to be yes
    set aux_cmd to SimPs2Keyboard.controller_command(wr.controller, PS2_CMD_WRITE_AUX_OUT)
    expect aux_cmd.ok to be yes
    set aux_wr to SimPs2Keyboard.controller_write_data(aux_cmd.controller, 28)
    expect aux_wr.ok to be yes
    expect aux_wr.reason to be "write_aux_out"
    set cmd2 to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    set wr2 to SimPs2Keyboard.controller_write_data(cmd2.controller, 6)
    expect wr2.controller.config to be 6
    expect wr2.controller.aux_enabled to be no
    expect SimPs2Keyboard.pk_controller_fast_ok(wr2.controller) to be yes
    set cmd3 to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_WRITE_CONFIG)
    set wr3 to SimPs2Keyboard.controller_write_data(cmd3.controller, 0)
    expect wr3.controller.aux_enabled to be no
    set drift to SimPs2Keyboard.controller_new()
    set drift.config to 2
    set drift.aux_enabled to no
    expect SimPs2Keyboard.pk_controller_fast_ok(drift) to be no
    set synced to SimPs2Keyboard.pk_controller_sane(drift)
    expect synced.aux_enabled to be yes
    expect SimPs2Keyboard.pk_bit_value(synced.config, 1) to be 1
    expect SimPs2Keyboard.pk_bit_value(synced.config, 2) to be 0
    set reverse to SimPs2Keyboard.controller_new()
    set reverse.config to 0
    set reverse.aux_enabled to yes
    expect SimPs2Keyboard.pk_controller_fast_ok(reverse) to be no
    set reverse_sane to SimPs2Keyboard.pk_controller_sane(reverse)
    expect reverse_sane.aux_enabled to be yes
    expect reverse_sane.config to be 2
end
test "ps2-keyboard-irq: non-boolean keyboard bad_state fails closed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.bad_state to "yes"
    set sane to SimPs2Keyboard.pk_keyboard_sane(kbd)
    expect sane.bad_state to be yes
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_state"
    set numeric to SimPs2Keyboard.keyboard_new()
    set numeric.bad_state to 1
    expect SimPs2Keyboard.pk_keyboard_sane(numeric).bad_state to be yes
    set fresh to SimPs2Keyboard.keyboard_new()
    set fresh.bad_state to nothing
    expect SimPs2Keyboard.pk_keyboard_sane(fresh).bad_state to be no
end
test "ps2-keyboard-irq: linear typed control scan rejects controls at the tail"
    import SimPs2Keyboard
    set big to ""
    repeat 4096 times
        set big to big + "a"
    end
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(big) to be no
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(big + "\u0001") to be yes
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(big + "\u007f") to be yes
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(big + "\t\n") to be no
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(big + "é") to be yes
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to big + "\u0001"
    set kbd.typed_chars to 4097
    set kbd.typed_bytes to 4097
    set kbd.typed_ascii to yes
    set kbd.typed_verified to big + "\u0001"
    set kbd.typed_verified_bytes to 4097
    set kbd.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(kbd)
    expect length(sane.typed) to be 4096
    expect sane.dropped >= 1 to be yes
end

test "ps2-keyboard-irq: direct mutation helpers reject closed bad-set and unattested keyboards"
    import SimPs2Keyboard
    set closed to SimPs2Keyboard.keyboard_new()
    set closed.queue to ["keep"]
    set closed.typed to "keep"
    set closed.dropped to 0
    set closed.failed_closed to yes
    set closed_typed to SimPs2Keyboard.pk_typed_append(closed, "x")
    expect closed_typed.typed to be "keep"
    expect closed_typed.dropped to be 1
    set closed_admit to SimPs2Keyboard.pk_queue_admit(closed, "x")
    expect closed_admit.ok to be no
    expect closed_admit.reason to be "fail_closed"
    expect closed_admit.keyboard.queue to be ["keep"]
    expect closed_admit.keyboard.typed to be "keep"
    expect closed_admit.dropped to be 1
    set bad_set to SimPs2Keyboard.keyboard_new()
    set bad_set.scancode_set to 3
    set bad_set.typed to "keep"
    set bad_set.queue to ["keep"]
    set bad_set.dropped to 0
    set bad_typed to SimPs2Keyboard.pk_typed_append(bad_set, "x")
    expect bad_typed.typed to be "keep"
    expect bad_typed.dropped to be 1
    set bad_admit to SimPs2Keyboard.pk_queue_admit(bad_set, "x")
    expect bad_admit.ok to be no
    expect bad_admit.reason to be "bad_scancode_set"
    expect bad_admit.keyboard.queue to be ["keep"]
    expect bad_admit.dropped to be 1
    set set_error_kbd to SimPs2Keyboard.keyboard_new()
    set set_error_kbd.set_error to yes
    set set_error_kbd.typed to "keep"
    set set_error_kbd.dropped to 0
    expect SimPs2Keyboard.pk_typed_append(set_error_kbd, "x").typed to be "keep"
    expect SimPs2Keyboard.pk_queue_admit(set_error_kbd, "x").reason to be "bad_scancode_set"
    set valid to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set valid_before to valid.dropped
    set appended to SimPs2Keyboard.pk_typed_append(valid, "x")
    expect appended.typed to be "x"
    expect appended.dropped to be valid_before
    set admitted to SimPs2Keyboard.pk_queue_admit(valid, "ok")
    expect admitted.ok to be yes
    expect admitted.keyboard.queue to be ["ok"]
    set tampered to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set tampered.attest_token to tampered.attest_token + 1
    set tampered.typed to "keep"
    set tampered.queue to ["keep"]
    set tampered.dropped to 0
    set tampered_typed to SimPs2Keyboard.pk_typed_append(tampered, "x")
    expect tampered_typed.typed to be "keep"
    expect tampered_typed.dropped > 0 to be yes
    set tampered_admit to SimPs2Keyboard.pk_queue_admit(tampered, "x")
    expect tampered_admit.ok to be no
    expect tampered_admit.reason to be "bad_state"
    expect tampered_admit.keyboard.queue to be ["keep"]
    set malformed_admit to SimPs2Keyboard.pk_queue_admit(nothing, "x")
    expect malformed_admit.ok to be no
    expect malformed_admit.reason to be "bad_state"
    set malformed_typed to SimPs2Keyboard.pk_typed_append("bad", "x")
    expect malformed_typed.kind to be "ps2-keyboard"
    expect malformed_typed.typed to be ""
    expect malformed_typed.bad_state to be yes
end
test "ps2-keyboard-irq: queue saturation drops new segments without mutating unread entries"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    repeat PS2_QUEUE_CAP - 1 times
        set q to push(q, "a")
    end
    set q to push(q, "sentinel")
    set kbd.queue to q
    set kbd.queue_index to 0
    set kbd.dropped to 0
    set kbd.overflow to 0
    set full to SimPs2Keyboard.pk_queue_admit(kbd, "new\nmore")
    expect full.ok to be yes
    expect full.evicted to be no
    expect full.overflowed to be yes
    expect full.reason to be "overflow"
    expect length(full.keyboard.queue) to be PS2_QUEUE_CAP
    expect full.keyboard.queue[0] to be "a"
    expect full.keyboard.queue[PS2_QUEUE_CAP - 1] to be "sentinel"
    expect full.keyboard.dropped to be 8
    expect full.keyboard.overflow to be 8
    expect full.dropped to be 8
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set q2 to []
    repeat PS2_QUEUE_CAP - 2 times
        set q2 to push(q2, "old")
    end
    set q2 to push(q2, "tail")
    set q2 to push(q2, "last")
    set kbd2.queue to q2
    set kbd2.queue_index to 2
    set kbd2.dropped to 0
    set kbd2.overflow to 0
    set partial to SimPs2Keyboard.pk_queue_admit(kbd2, "x\ny\nz")
    expect partial.ok to be yes
    expect partial.overflowed to be yes
    expect partial.keyboard.queue_index to be 0
    expect length(partial.keyboard.queue) to be PS2_QUEUE_CAP
    expect partial.keyboard.queue[0] to be "old"
    expect partial.keyboard.queue[PS2_QUEUE_CAP - 4] to be "tail"
    expect partial.keyboard.queue[PS2_QUEUE_CAP - 3] to be "last"
    expect partial.keyboard.queue[PS2_QUEUE_CAP - 2] to be "x"
    expect partial.keyboard.queue[PS2_QUEUE_CAP - 1] to be "\n"
    expect partial.keyboard.dropped to be 3
    expect partial.keyboard.overflow to be 3
    expect partial.dropped to be 3
end
test "ps2-keyboard-irq: multibyte queue normalization and admission account codepoints by UTF-8 byte caps"
    import SimPs2Keyboard
    set wide12 to ""
    repeat 12 times
        set wide12 to wide12 + "é"
    end
    expect length(bytes_from_text(wide12)) to be 24
    set norm12 to SimPs2Keyboard.pk_queue_text_normalize(wide12, PS2_QUEUE_ENTRY_CAP)
    expect norm12.segments to be ["éééééééé"]
    expect length(bytes_from_text(norm12.segments[0])) to be PS2_QUEUE_ENTRY_CAP
    expect norm12.dropped to be 8
    expect norm12.truncated to be yes
    expect length(bytes_from_text(wide12)) - length(bytes_from_text(norm12.segments[0])) to be norm12.dropped
    set admitted to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), wide12)
    expect admitted.ok to be yes
    expect admitted.overflowed to be no
    expect admitted.dropped to be 8
    expect admitted.keyboard.dropped to be 8
    expect admitted.keyboard.overflow to be 0
    expect admitted.keyboard.queue to be ["éééééééé"]
    expect length(bytes_from_text(admitted.keyboard.queue[0])) <= PS2_QUEUE_ENTRY_CAP to be yes
    set full_kbd to SimPs2Keyboard.keyboard_new()
    set full_q to []
    repeat PS2_QUEUE_CAP times
        set full_q to push(full_q, "q")
    end
    set full_kbd.queue to full_q
    set full_kbd.queue_index to 0
    set full_kbd.dropped to 0
    set full_kbd.overflow to 0
    set rejected to SimPs2Keyboard.pk_queue_admit(full_kbd, wide12)
    expect rejected.ok to be yes
    expect rejected.evicted to be no
    expect rejected.overflowed to be yes
    expect rejected.reason to be "overflow"
    expect rejected.dropped to be 24
    expect rejected.keyboard.dropped to be 24
    expect rejected.keyboard.overflow to be 16
    expect length(rejected.keyboard.queue) to be PS2_QUEUE_CAP
    expect rejected.keyboard.queue[0] to be "q"
    expect rejected.keyboard.queue[PS2_QUEUE_CAP - 1] to be "q"
    set empty_full to SimPs2Keyboard.keyboard_new()
    set empty_q to []
    repeat PS2_QUEUE_CAP times
        set empty_q to push(empty_q, "z")
    end
    set empty_full.queue to empty_q
    set empty_full.dropped to 0
    set empty_full.overflow to 0
    set empty_rejected to SimPs2Keyboard.pk_queue_admit(empty_full, "\u0001")
    expect empty_rejected.ok to be yes
    expect empty_rejected.overflowed to be yes
    expect empty_rejected.dropped to be 2
    expect empty_rejected.keyboard.dropped to be 2
    expect empty_rejected.keyboard.overflow to be 1
end
test "ps2-keyboard-irq: failed re-init clears stale runtime, pause, controller, and gate state"
    import SimPs2Keyboard
    set dirty to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set dirty.queue to ["stale", "tail"]
    set dirty.queue_index to 0
    set dirty.inbox to [28, 29]
    set dirty.events to [0, 1]
    set dirty.typed to "stale"
    set dirty.typed_chars to 5
    set dirty.typed_bytes to 5
    set dirty.typed_ascii to yes
    set dirty.typed_verified to "stale"
    set dirty.typed_verified_bytes to 5
    set dirty.typed_verified_ascii to yes
    set dirty.extended to yes
    set dirty.break_pending to yes
    set dirty.pause_remaining to 3
    set dirty.pause_expected to [1]
    set dirty.pause_buffer to [2]
    set dirty.pause_seq to [3]
    set dirty.shift to yes
    set dirty.ctrl to yes
    set dirty.alt to yes
    set dirty.left_shift to yes
    set dirty.caps to yes
    set dirty.num to yes
    set dirty.scroll to yes
    set dirty.leds to 7
    set dirty.pressed to ["stale"]
    set dirty.gate_fail_sig to 777
    set stale_pending to SimPs2Keyboard.controller_command(dirty.controller, PS2_CMD_WRITE_CONFIG)
    expect stale_pending.ok to be yes
    set dirty.controller to stale_pending.controller
    expect dirty.controller.pending to be "write_config"
    set stale_ctrl to dirty.controller
    set stale_ctrl.out to [170]
    set stale_ctrl.response_flags to [yes]
    set stale_ctrl.out_index to 0
    set stale_ctrl.last_was_command to yes
    set dirty.controller to stale_ctrl
    set failed to SimPs2Keyboard.keyboard_init(dirty)
    expect failed.init to be no
    expect failed.init_reason to be "self_test"
    expect failed.failed_closed to be yes
    expect failed.self_test to be no
    expect failed.interface_ok to be no
    expect failed.attested to be no
    expect failed.attest_token to be 0
    expect failed.gate_fail_sig to be 0
    expect failed.bad_state to be no
    expect failed.queue to be []
    expect failed.queue_index to be 0
    expect failed.inbox to be []
    expect failed.events to be []
    expect failed.typed to be ""
    expect failed.typed_chars to be 0
    expect failed.typed_bytes to be 0
    expect failed.typed_verified to be ""
    expect failed.typed_verified_bytes to be 0
    expect failed.extended to be no
    expect failed.break_pending to be no
    expect failed.pause_remaining to be 0
    expect failed.pause_expected to be []
    expect failed.pause_buffer to be []
    expect failed.pause_seq to be []
    expect failed.shift to be no
    expect failed.ctrl to be no
    expect failed.alt to be no
    expect failed.left_shift to be no
    expect failed.caps to be no
    expect failed.num to be no
    expect failed.scroll to be no
    expect failed.leds to be 0
    expect failed.pressed to be []
    expect failed.config to be 16
    expect failed.controller.out to be []
    expect failed.controller.response_flags to be []
    expect failed.controller.out_index to be 0
    expect failed.controller.pending to be ""
    expect failed.controller.inbuf to be 0
    expect failed.controller.last_was_command to be no
    expect failed.controller.bat_pending to be no
    expect failed.controller.overrun to be no
    expect failed.controller.self_test_ok to be no
    expect failed.controller.self_test_token to be 0
    expect failed.controller.irq_enabled to be no
    expect failed.controller.keyboard_enabled to be no
    expect failed.controller.config to be 16
    expect SimPs2Keyboard.controller_status(failed.controller) to be 16
    set dropped_before_gate to failed.dropped
    set gate_one to SimPs2Keyboard.keyboard_require_init(failed)
    expect gate_one.ok to be no
    expect gate_one.keyboard.dropped to be dropped_before_gate + 1
    expect gate_one.keyboard.gate_fail_sig > 0 to be yes
    set gate_two to SimPs2Keyboard.keyboard_require_init(gate_one.keyboard)
    expect gate_two.ok to be no
    expect gate_two.keyboard.dropped to be gate_one.keyboard.dropped
    set reenable to SimPs2Keyboard.controller_command(gate_two.keyboard.controller, PS2_CMD_ENABLE_KBD)
    expect reenable.ok to be yes
    set reopened to gate_two.keyboard
    set reopened.controller to reenable.controller
    set still_blocked to SimPs2Keyboard.keyboard_decode(reopened, 28)
    expect still_blocked.ok to be no
    expect still_blocked.reason to be "fail_closed"
    set bad_state_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_state_kbd.queue to ["stale"]
    set bad_state_kbd.events to [0]
    set bad_state_kbd.pause_remaining to 2
    set bad_state_kbd.pause_expected to [1]
    set bad_state_kbd.shift to yes
    set bad_state_kbd.gate_fail_sig to 999
    set bad_ctrl to bad_state_kbd.controller
    set bad_ctrl.bad_state to yes
    set bad_state_kbd.controller to bad_ctrl
    set bad_failed to SimPs2Keyboard.keyboard_init(bad_state_kbd)
    expect bad_failed.init to be no
    expect bad_failed.init_reason to be "bad_controller_state"
    expect bad_failed.bad_state to be yes
    expect bad_failed.failed_closed to be yes
    expect bad_failed.queue to be []
    expect bad_failed.events to be []
    expect bad_failed.pause_remaining to be 0
    expect bad_failed.pause_expected to be []
    expect bad_failed.shift to be no
    expect bad_failed.gate_fail_sig to be 0
    expect bad_failed.controller.bad_state to be yes
    expect bad_failed.controller.keyboard_enabled to be no
    expect bad_failed.controller.config to be 16
    set bad_set_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad_set_kbd.scancode_set to 3
    set bad_set_kbd.queue to ["stale"]
    set bad_set_kbd.queue_index to 0
    set bad_set_kbd.inbox to [28]
    set bad_set_kbd.pause_remaining to 4
    set bad_set_kbd.pause_buffer to [2]
    set bad_set_kbd.gate_fail_sig to 55
    set bad_set_failed to SimPs2Keyboard.keyboard_init(bad_set_kbd)
    expect bad_set_failed.init to be no
    expect bad_set_failed.init_reason to be "bad_scancode_set"
    expect bad_set_failed.failed_closed to be yes
    expect bad_set_failed.set_error to be yes
    expect bad_set_failed.queue to be []
    expect bad_set_failed.queue_index to be 0
    expect bad_set_failed.inbox to be []
    expect bad_set_failed.pause_remaining to be 0
    expect bad_set_failed.pause_buffer to be []
    expect bad_set_failed.gate_fail_sig to be 0
    expect bad_set_failed.controller.keyboard_enabled to be no
    expect bad_set_failed.controller.config to be 16
end
test "ps2-keyboard-irq: bit index domain is exactly 0..52 for safe integer masks"
    import SimPs2Keyboard
    set high_bit to 1
    repeat PS2_BIT_INDEX_MAX times
        set high_bit to high_bit * 2
    end
    expect high_bit to be 4503599627370496
    set zero_mask to 0
    set bit52 to SimPs2Keyboard.pk_set_bit(zero_mask, PS2_BIT_INDEX_MAX, 1)
    expect bit52 to be high_bit
    expect SimPs2Keyboard.pk_bit_value(bit52, PS2_BIT_INDEX_MAX) to be 1
    expect SimPs2Keyboard.pk_set_bit(bit52, PS2_BIT_INDEX_MAX, 0) to be 0
    expect SimPs2Keyboard.pk_set_bit(zero_mask, 52.0, 1) to be high_bit
    set full_mask to PS2_MASK_CAP
    expect SimPs2Keyboard.pk_bit_value(full_mask, 52) to be 1
    expect SimPs2Keyboard.pk_set_bit(full_mask, 52, 0) to be PS2_MASK_CAP - high_bit
    expect SimPs2Keyboard.pk_set_bit(zero_mask, 53, 1) to be 0
    expect SimPs2Keyboard.pk_set_bit(zero_mask, 63, 1) to be 0
    expect SimPs2Keyboard.pk_set_bit(full_mask, 53, 0) to be PS2_MASK_CAP
    expect SimPs2Keyboard.pk_bit_value(full_mask, 53) to be 0
    expect SimPs2Keyboard.pk_bit_value(full_mask, 63) to be 0
    expect SimPs2Keyboard.pk_bit_value(full_mask, 64) to be 0
    expect SimPs2Keyboard.pk_set_bit(zero_mask, 52, 2) to be 0
end

test "ps2-keyboard-irq: public controller edge and failure cases"
    import SimPs2Keyboard

    set rs_bad to SimPs2Keyboard.controller_read_status(nothing)
    expect rs_bad.ok to be no
    expect rs_bad.reason to be "bad_controller_state"

    set rd_bad to SimPs2Keyboard.controller_read_data("bad")
    expect rd_bad.ok to be no
    expect rd_bad.reason to be "bad_controller_state"

    set r_bad to SimPs2Keyboard.controller_read([])
    expect r_bad.ok to be no
    expect r_bad.reason to be "bad_controller_state"

    set cmd_bad to SimPs2Keyboard.controller_command(nothing, 170)
    expect cmd_bad.ok to be no
    expect cmd_bad.reason to be "bad_controller_state"

    set wd_bad to SimPs2Keyboard.controller_write_data(nothing, 1)
    expect wd_bad.ok to be no
    expect wd_bad.reason to be "bad_controller_state"

    set recv_bad to SimPs2Keyboard.controller_receive(nothing, 28)
    expect recv_bad.ok to be no
    expect recv_bad.reason to be "bad_controller_state"

    set tpo_bad to SimPs2Keyboard.controller_try_push_output(nothing, 28)
    expect tpo_bad.ok to be no
    expect tpo_bad.reason to be "bad_controller_state"

    set tpr_bad to SimPs2Keyboard.controller_try_push_response(nothing, 28)
    expect tpr_bad.ok to be no
    expect tpr_bad.reason to be "bad_controller_state"

    set pushed to SimPs2Keyboard.controller_push_output(SimPs2Keyboard.controller_new(), 65)
    expect SimPs2Keyboard.controller_pending_output(pushed) to be 1

    expect SimPs2Keyboard.controller_has_output(nothing) to be no
    expect SimPs2Keyboard.controller_pending_output(nothing) to be 0
    expect SimPs2Keyboard.controller_irq_line(nothing) to be 0
    expect SimPs2Keyboard.controller_status(nothing) to be 0

    set st_bad to SimPs2Keyboard.controller_stats(nothing)
    expect st_bad.pending_output to be 0
    expect st_bad.commands to be 0

    set rs to SimPs2Keyboard.controller_resync(nothing)
    expect rs.kind to be "i8042"

    set c1 to SimPs2Keyboard.controller_new()
    set c2 to SimPs2Keyboard.new_controller()
    set c3 to SimPs2Keyboard.ps2_new()
    expect c1.kind to be "i8042"
    expect c2.kind to be "i8042"
    expect c3.kind to be "i8042"
end

test "ps2-keyboard-irq: public keyboard edge and failure cases"
    import SimPs2Keyboard
    expect SimPs2Keyboard.keyboard_pending(nothing) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(nothing) to be 0

    set mods to SimPs2Keyboard.keyboard_modifiers(nothing)
    expect mods.shift to be no
    expect mods.ctrl to be no
    expect mods.alt to be no

    set stats to SimPs2Keyboard.keyboard_stats(nothing)
    expect stats.init to be no
    expect stats.queued to be 0

    set k0 to SimPs2Keyboard.keyboard_new()
    set k1 to SimPs2Keyboard.new_keyboard()
    expect k0.kind to be "ps2-keyboard"
    expect k1.kind to be "ps2-keyboard"

    set badset to SimPs2Keyboard.keyboard_new_set(3)
    expect badset.set_error to be yes
    set checked to SimPs2Keyboard.keyboard_new_set_checked(0)
    expect checked.ok to be no
    expect checked.reason to be "bad_scancode_set"

    expect SimPs2Keyboard.keyboard_name(SimPs2Keyboard.keyboard_new(), 999, no) to be ""
    expect SimPs2Keyboard.keyboard_name(SimPs2Keyboard.keyboard_new_set(1), 30, no) to be "a"

    set kled to SimPs2Keyboard.keyboard_new()
    set kled.caps to yes
    set kled.num to yes
    set kled.scroll to yes
    expect SimPs2Keyboard.keyboard_led_byte(kled) to be 7

    set sync_bad to SimPs2Keyboard.keyboard_sync_leds(nothing)
    expect sync_bad.failed_closed to be yes

    set clr_bad to SimPs2Keyboard.keyboard_clear_buffer(nothing)
    expect clr_bad.queue to be []

    set flush_bad to SimPs2Keyboard.keyboard_flush(nothing)
    expect flush_bad.kind to be "ps2-keyboard"

    set raw_bad to SimPs2Keyboard.keyboard_raw_send_byte(SimPs2Keyboard.keyboard_new(), -1)
    expect raw_bad.ok to be no
    expect raw_bad.reason to be "bad_byte"

    set raw_bytes_bad to SimPs2Keyboard.keyboard_raw_send_bytes(SimPs2Keyboard.keyboard_new(), "nope")
    expect raw_bytes_bad.ok to be no
    expect raw_bytes_bad.reason to be "bad_bytes"

    set raw_deliver_bad to SimPs2Keyboard.keyboard_raw_deliver(SimPs2Keyboard.keyboard_new(), 999)
    expect raw_deliver_bad.ok to be no
    expect raw_deliver_bad.reason to be "bad_byte"

    set raw_irq_bad to SimPs2Keyboard.keyboard_raw_irq(nothing)
    expect raw_irq_bad.ok to be no
    expect raw_irq_bad.reason to be "bad_state"

    set gs to SimPs2Keyboard.keyboard_gate_send(nothing, 28)
    expect gs.ok to be no
    expect gs.reason to be "bad_state"

    set gsb to SimPs2Keyboard.keyboard_gate_send_bytes(nothing, [28])
    expect gsb.ok to be no
    expect gsb.reason to be "bad_state"

    set gi to SimPs2Keyboard.keyboard_gate_irq(nothing)
    expect gi.ok to be no
    expect gi.reason to be "bad_state"

    set grc to SimPs2Keyboard.keyboard_gate_read_char(nothing)
    expect grc.ok to be no
    expect grc.reason to be "bad_state"

    set grl to SimPs2Keyboard.keyboard_gate_read_line(nothing)
    expect grl.ok to be no
    expect grl.reason to be "bad_state"
end

test "ps2-keyboard-irq: public machine edge and failure cases"
    import SimPs2Keyboard
    set m to SimPs2Keyboard.keyboard_machine_new()
    expect m.kind to be "ps2-keyboard-machine"

    set bad_send to SimPs2Keyboard.keyboard_machine_send(m, -1)
    expect bad_send.ok to be no
    expect bad_send.reason to be "bad_byte"

    set bad_bytes to SimPs2Keyboard.keyboard_machine_send_bytes(m, nothing)
    expect bad_bytes.ok to be no
    expect bad_bytes.reason to be "bad_bytes"

    set empty_char to SimPs2Keyboard.keyboard_machine_read_char(m)
    expect empty_char.ok to be no
    expect empty_char.reason to be "empty"

    set empty_line to SimPs2Keyboard.keyboard_machine_read_line(m)
    expect empty_line.ok to be no
    expect empty_line.reason to be "empty"

    set sent to SimPs2Keyboard.keyboard_machine_send(m, 28)
    expect sent.ok to be yes
    set irq to SimPs2Keyboard.keyboard_machine_irq(sent.machine)
    expect irq.ok to be yes
    expect irq.text to be "a"

    set stats to SimPs2Keyboard.keyboard_machine_stats(irq.machine)
    expect stats.handled to be 1

    set flushed to SimPs2Keyboard.keyboard_machine_flush(irq.machine)
    expect flushed.ok to be yes
    expect flushed.machine.kind to be "ps2-keyboard-machine"
end

test "ps2-keyboard-irq: public self-test token oracle is disabled while controllers issue bounded tokens"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_self_test_token(0) to be 0
    expect SimPs2Keyboard.pk_self_test_token(-1) to be 0
    expect SimPs2Keyboard.pk_self_test_token(1) to be 0
    expect SimPs2Keyboard.pk_self_test_token(1.5) to be 0
    expect SimPs2Keyboard.pk_self_test_token(PS2_CHECKSUM_MSG_CAP) to be 0
    expect SimPs2Keyboard.pk_self_test_token(PS2_CHECKSUM_MSG_CAP + 1) to be 0
    expect SimPs2Keyboard.pk_self_test_token("1") to be 0
    set ctrl to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST).controller
    expect ctrl.self_test_token > 0 and ctrl.self_test_token <= PS2_MASK_CAP to be yes
    expect ctrl.self_test_token is not SimPs2Keyboard.pk_self_test_token(ctrl.self_test_seq) to be yes
    expect SimPs2Keyboard.pk_controller_attested(ctrl) to be yes
    set first_token to ctrl.self_test_token
    set drained to SimPs2Keyboard.controller_read_data(ctrl)
    expect drained.ok to be yes
    set ctrl to drained.controller
    set self to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_SELF_TEST)
    expect self.ok to be yes
    expect self.reason to be "self_test"
    expect self.controller.self_test_seq to be ctrl.self_test_seq + 1
    expect self.controller.self_test_token > 0 and self.controller.self_test_token <= PS2_MASK_CAP to be yes
    expect self.controller.self_test_token is not first_token to be yes
    expect SimPs2Keyboard.pk_controller_attested(self.controller) to be yes
end
test "ps2-keyboard-irq: review hardening trusted crypto helpers are not importable"
    import SimPs2Keyboard
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    expect contains(source, "export all") to be no
    set export_tail to text.slice(source, length(source) - 6400, 6400)
    expect contains(export_tail, "    export ") to be yes
    expect contains(export_tail, " keyboard_irq,") to be yes
    expect contains(export_tail, " keyboard_require_init,") to be yes
    expect contains(export_tail, " controller_command,") to be yes
    set hidden_names to [
        "keyboard_attestation_mode",
        "pk_attest_bool_code",
        "pk_attest_count_code",
        "pk_attest_device_fingerprint_bytes",
        "pk_attest_device_generate_key",
        "pk_attest_device_hex_decode",
        "pk_attest_device_hex_encode",
        "pk_attest_device_root_key",
        "pk_attest_device_secret_ensure",
        "pk_attest_device_secret_reload",
        "pk_attest_device_secret_reload_from",
        "pk_attest_fast_hashbytes",
        "pk_attest_fast_hmac32",
        "pk_attest_full_matches",
        "pk_attest_full_matches_state",
        "pk_attest_mac_bytes",
        "pk_attest_mac_count",
        "pk_attest_mix",
        "pk_attest_nonce_fallback",
        "pk_attest_nonce_key",
        "pk_attest_nonce_new",
        "pk_attest_nonce_validate",
        "pk_attest_seal_mix_int",
        "pk_attest_seal_mix_list",
        "pk_attest_seq_tag",
        "pk_attest_state_payload",
        "pk_attest_state_tag",
        "pk_attest_tag_eq",
        "pk_bytes_eq_ct_probe",
        "pk_cap_verify_cache_match",
        "pk_cap_verify_cache_store",
        "pk_checksum_hash_bytes",
        "pk_checksum_mix",
        "pk_clear_controller_attestation",
        "pk_controller_attest_broken",
        "pk_controller_attest_cache_matches",
        "pk_controller_attest_cap_matches_state",
        "pk_controller_attest_capture",
        "pk_controller_attest_capture_trusted",
        "pk_controller_attest_claimed",
        "pk_controller_attest_clear_cap_ok",
        "pk_controller_attest_clear_state_fields_ok",
        "pk_controller_attest_clear_state_ok",
        "pk_controller_attest_fields_compute",
        "pk_controller_attest_fields_only",
        "pk_controller_attest_finish",
        "pk_controller_attest_finish_trusted",
        "pk_controller_attest_legacy_partial",
        "pk_controller_attest_loose_ok",
        "pk_controller_attest_preclear",
        "pk_controller_attest_rebind",
        "pk_controller_attest_restore",
        "pk_controller_attest_seal_ok",
        "pk_controller_attest_set_cache",
        "pk_controller_attest_snapshot",
        "pk_controller_attest_state_valid",
        "pk_controller_cap_payload",
        "pk_controller_cap_tag_for",
        "pk_controller_detach",
        "pk_controller_seal_for",
        "pk_controller_shallow_copy",
        "pk_count_eq_ct_probe",
        "pk_dec_bytes",
        "pk_hmac_sha256",
        "pk_hmac_sha256_fast",
        "pk_mac_count",
        "pk_self_test_token",
        "pk_sha256_bytes",
        "pk_sha256_bytes_fast",
        "pk_sha256_compress",
        "pk_sha_big0",
        "pk_sha_big1",
        "pk_sha_ch",
        "pk_sha_maj",
        "pk_sha_small0",
        "pk_sha_small1",
        "pk_verify_cache_match",
        "pk_verify_cache_store"
    ]
    set hidden_count to 0
    set hi to 0
    while hi < length(hidden_names)
        set hn to hidden_names[hi]
        if contains(export_tail, " " + hn + ",") is yes or contains(export_tail, " " + hn + "\n") is yes then
            set hidden_count to hidden_count + 1
        end
        set hi to hi + 1
    end
    expect hidden_count to be 0
    set ctrl to SimPs2Keyboard.controller_new()
    expect SimPs2Keyboard.pk_controller_attested(ctrl) to be no
end
test "ps2-keyboard-irq: review hardening HMAC and attestation mutation helpers stay private"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect SimPs2Keyboard.pk_controller_attested(healthy.controller) to be yes
    set forged to healthy.controller
    set forged.self_test_token to forged.self_test_token + 1
    expect SimPs2Keyboard.pk_controller_attested(forged) to be no
    set forged_ok to healthy.controller
    set forged_ok.self_test_tag to []
    set forged_ok.self_test_ok to yes
    expect SimPs2Keyboard.pk_controller_attested(forged_ok) to be no
    set cleared to SimPs2Keyboard.pk_controller_sane(forged_ok)
    expect cleared.self_test_ok to be no
    expect length(cleared.self_test_tag) to be 0
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    set export_tail to text.slice(source, length(source) - 6400, 6400)
    expect contains(export_tail, " pk_hmac_sha256,") to be no
    expect contains(export_tail, " pk_controller_attest_finish,") to be no
    expect contains(export_tail, " pk_clear_controller_attestation,") to be no
end
test "ps2-keyboard-irq: attestation material predicate enforces full verification"
    import SimPs2Keyboard
    set bare to SimPs2Keyboard.controller_new()
    expect SimPs2Keyboard.pk_controller_attest_material(bare) to be no
    set only_ok to SimPs2Keyboard.controller_new()
    set only_ok.self_test_ok to yes
    expect SimPs2Keyboard.pk_controller_attest_material(only_ok) to be no
    set only_seq to SimPs2Keyboard.controller_new()
    set only_seq.self_test_seq to 1
    expect SimPs2Keyboard.pk_controller_attest_material(only_seq) to be no
    set only_token to SimPs2Keyboard.controller_new()
    set only_token.self_test_token to 123
    expect SimPs2Keyboard.pk_controller_attest_material(only_token) to be no
    set legacy to SimPs2Keyboard.controller_new()
    set legacy.self_test_ok to yes
    set legacy.self_test_seq to 1
    set legacy.self_test_token to SimPs2Keyboard.pk_attest_mix(1)
    expect SimPs2Keyboard.pk_controller_attest_material(legacy) to be no
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attest_material(healthy) to be yes
    set bad_token to healthy
    set bad_token.self_test_token to bad_token.self_test_token + 1
    expect SimPs2Keyboard.pk_controller_attest_material(bad_token) to be no
    set bad_secret to healthy
    set bad_secret.attest_nonce to "0123456789abcdef"
    expect SimPs2Keyboard.pk_controller_attest_material(bad_secret) to be no
    expect SimPs2Keyboard.pk_controller_attest_material({kind: "i8042"}) to be no
    expect SimPs2Keyboard.pk_controller_attest_material(nothing) to be no
end

test "ps2-keyboard-irq: count equality comparisons use fixed probes and reject malformed values"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_count_eq_ct(0, 0) to be yes
    expect SimPs2Keyboard.pk_count_eq_ct(123, 123) to be yes
    expect SimPs2Keyboard.pk_count_eq_ct(123, 124) to be no
    expect SimPs2Keyboard.pk_count_eq_ct(PS2_MASK_CAP, PS2_MASK_CAP) to be yes
    expect SimPs2Keyboard.pk_count_eq_ct(PS2_MASK_CAP, PS2_MASK_CAP - 1) to be no
    expect SimPs2Keyboard.pk_count_eq_ct(-1, -1) to be no
    expect SimPs2Keyboard.pk_count_eq_ct(1.5, 1.5) to be no
    expect SimPs2Keyboard.pk_count_eq_ct(nothing, nothing) to be no
    set eq_probe to SimPs2Keyboard.pk_count_eq_ct_probe(77, 77)
    expect eq_probe.equal to be yes
    expect eq_probe.probes to be PS2_BIT_INDEX_MAX + 1
    set bad_probe to SimPs2Keyboard.pk_count_eq_ct_probe("77", "77")
    expect bad_probe.equal to be no
    expect bad_probe.probes to be PS2_BIT_INDEX_MAX + 1
end

test "ps2-keyboard-irq: malformed name tables restore sanitized defaults instead of blanking"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set default_names to kbd.set2_names
    set kbd.set2_names to nothing
    set kbd.set1_names to "bad"
    set kbd.set2_ext_names to []
    set kbd.set1_ext_names to [1, 2, 3]
    set restored to SimPs2Keyboard.pk_keyboard_sane_full(kbd)
    expect restored.set2_names to be default_names
    expect restored.set2_names[28] to be "a"
    expect restored.set1_names[30] to be "a"
    expect restored.set2_ext_names[117] to be "up"
    expect restored.set1_ext_names[72] to be "up"
    expect restored.dropped > 0 to be yes
    expect restored.overflow > 0 to be yes
    expect restored.bad_state to be yes
    set decoded to SimPs2Keyboard.keyboard_decode(restored, 28)
    expect decoded.ok to be no
    expect decoded.reason to be "bad_state"
    set checked to SimPs2Keyboard.pk_sane_name_table_checked("broken", default_names)
    expect checked[28] to be "a"
    set checked_empty to SimPs2Keyboard.pk_sane_name_table_checked([], default_names)
    expect checked_empty[28] to be "a"
    set checked_bad_entry to SimPs2Keyboard.pk_sane_name_table_checked([1, 2], default_names)
    expect checked_bad_entry[28] to be "a"
end

test "ps2-keyboard-irq: keyboard clone isolates event records and last_event"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set decoded to SimPs2Keyboard.keyboard_decode(kbd, 28)
    set source to decoded.keyboard
    set copy to SimPs2Keyboard.pk_keyboard_copy(source)
    expect copy.last_event.name to be "a"
    expect copy.events[0].name to be "a"
    set copy_event to copy.events[0]
    set copy_event.name to "forged"
    set copy_last to copy.last_event
    set copy_last.name to "forged_last"
    set copy.events to SimPs2Keyboard.pk_list_set(copy.events, 0, copy_event)
    set copy.last_event to copy_last
    expect source.events[0].name to be "a"
    expect source.last_event.name to be "a"
    expect copy.events[0].name to be "forged"
    expect copy.last_event.name to be "forged_last"
    set stats to SimPs2Keyboard.keyboard_stats(source)
    expect stats.events to be 1
    set fresh to SimPs2Keyboard.pk_keyboard_copy(source)
    expect fresh.events[0].name to be "a"
    expect fresh.last_event.name to be "a"
end

test "ps2-keyboard-irq: controller sanitizer clears entire inconsistent attestation block"
    import SimPs2Keyboard
    set healthy_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set healthy to healthy_kbd.controller
    set bad_token to healthy
    set bad_token.self_test_token to bad_token.self_test_token + 1
    expect SimPs2Keyboard.pk_controller_fast_ok(bad_token) to be no
    set sane_token to SimPs2Keyboard.pk_controller_sane(bad_token)
    expect sane_token.self_test_ok to be no
    expect sane_token.self_test_seq to be 0
    expect sane_token.self_test_token to be 0
    expect SimPs2Keyboard.pk_controller_attested(sane_token) to be no

    set replay to healthy
    set replay.self_test_seq to replay.self_test_seq + 1
    expect SimPs2Keyboard.pk_controller_fast_ok(replay) to be no
    set sane_replay to SimPs2Keyboard.pk_controller_sane(replay)
    expect sane_replay.self_test_ok to be no
    expect sane_replay.self_test_seq to be 0
    expect sane_replay.self_test_token to be 0

    set huge to 1000000000000000000000000000000000000
    set overflowed to healthy
    set overflowed.self_test_seq to huge
    expect SimPs2Keyboard.pk_controller_fast_ok(overflowed) to be no
    set sane_overflow to SimPs2Keyboard.pk_controller_sane(overflowed)
    expect sane_overflow.self_test_ok to be no
    expect sane_overflow.self_test_seq to be 0
    expect sane_overflow.self_test_token to be 0

    set coerced to healthy
    set coerced.self_test_ok to "yes"
    expect SimPs2Keyboard.pk_controller_fast_ok(coerced) to be no
    set sane_coerced to SimPs2Keyboard.pk_controller_sane(coerced)
    expect sane_coerced.self_test_ok to be no
    expect sane_coerced.self_test_seq to be 0
    expect sane_coerced.self_test_token to be 0
end
test "ps2-keyboard-irq: keyed HMAC tokens authenticate state and reject public oracle and legacy checksum forgery"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set original to healthy.controller
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(original) to be yes
    expect SimPs2Keyboard.pk_controller_attested(original) to be yes
    set forged to original
    set seq to original.self_test_seq + 1
    set forged_token to SimPs2Keyboard.pk_self_test_token(seq)
    expect forged_token to be 0
    set forged.self_test_seq to seq
    set forged.self_test_token to forged_token
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(forged) to be no
    expect SimPs2Keyboard.pk_controller_attested(forged) to be no
    set legacy to original
    set legacy.self_test_token to SimPs2Keyboard.pk_attest_mix(legacy.self_test_seq)
    expect SimPs2Keyboard.pk_controller_attested(legacy) to be no
    set other to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set replay_other to original
    set replay_other.self_test_token to other.controller.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(replay_other) to be no
    set forged_kbd to healthy
    set forged_kbd.controller to forged
    set forged_kbd.attest_token to forged_token
    expect SimPs2Keyboard.keyboard_require_init(forged_kbd).ok to be no
    set tampered to original
    set tampered.self_test_token to original.self_test_token + 1
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(tampered) to be no
    expect SimPs2Keyboard.pk_controller_attested(tampered) to be no
    set sane_forged to SimPs2Keyboard.pk_controller_sane(tampered)
    expect sane_forged.self_test_ok to be no
    expect sane_forged.self_test_seq to be 0
    expect sane_forged.self_test_token to be 0
end
test "ps2-keyboard-irq: stale checksum token is rejected after sequence advance"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set old_token to healthy.controller.self_test_token
    set replayed to healthy.controller
    set replayed.self_test_seq to replayed.self_test_seq + 1
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(replayed) to be no
    expect SimPs2Keyboard.pk_controller_attested(replayed) to be no
    set sane_replay to SimPs2Keyboard.pk_controller_sane(replayed)
    expect sane_replay.self_test_ok to be no
    expect sane_replay.self_test_seq to be 0
    expect sane_replay.self_test_token to be 0
    expect sane_replay.self_test_token is not old_token to be yes
end
test "ps2-keyboard-irq: keyboard sanitizer clears controller and keyboard attestation as a pair"
    import SimPs2Keyboard
    set broken_ctrl_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set broken_ctrl to broken_ctrl_kbd.controller
    set broken_ctrl.self_test_token to 0
    set broken_ctrl_kbd.controller to broken_ctrl
    set sane_broken to SimPs2Keyboard.keyboard_sane(broken_ctrl_kbd)
    expect sane_broken.attested to be no
    expect sane_broken.attest_token to be 0
    expect sane_broken.controller.self_test_ok to be no
    expect sane_broken.controller.self_test_seq to be 0
    expect sane_broken.controller.self_test_token to be 0

    set broken_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set broken_kbd.attested to no
    set sane_kbd to SimPs2Keyboard.keyboard_sane(broken_kbd)
    expect sane_kbd.attested to be no
    expect sane_kbd.attest_token to be 0
    expect sane_kbd.controller.self_test_ok to be no
    set decoded_broken to SimPs2Keyboard.keyboard_decode(broken_kbd, 28)
    expect decoded_broken.ok to be no
    expect decoded_broken.reason to be "bad_state"

    set mismatched_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set mismatched_kbd.attest_token to mismatched_kbd.attest_token + 1
    set sane_mismatch to SimPs2Keyboard.keyboard_sane(mismatched_kbd)
    expect sane_mismatch.attested to be no
    expect sane_mismatch.attest_token to be 0
    expect sane_mismatch.controller.self_test_ok to be no
    expect sane_mismatch.controller.self_test_seq to be 0
    expect sane_mismatch.controller.self_test_token to be 0
end
test "ps2-keyboard-irq: flag normalization rejects malformed values fail-closed"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_normalize_flag(yes) to be yes
    expect SimPs2Keyboard.pk_normalize_flag(no) to be no
    expect SimPs2Keyboard.pk_normalize_flag("yes") to be no
    expect SimPs2Keyboard.pk_normalize_flag("no") to be no
    expect SimPs2Keyboard.pk_normalize_flag(1) to be no
    expect SimPs2Keyboard.pk_normalize_flag(0) to be no
    expect SimPs2Keyboard.pk_normalize_flag(nothing) to be no
    expect SimPs2Keyboard.pk_fail_closed_flag(yes) to be yes
    expect SimPs2Keyboard.pk_fail_closed_flag(no) to be no
    expect SimPs2Keyboard.pk_fail_closed_flag("yes") to be no
    expect SimPs2Keyboard.pk_fail_closed_flag("no") to be no
    expect SimPs2Keyboard.pk_fail_closed_flag(1) to be no
    expect SimPs2Keyboard.pk_fail_closed_flag(nothing) to be no
end

test "ps2-keyboard-irq: controller sanitizer fail-closes malformed positive boolean flags"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.irq_enabled to "yes"
    set ctrl.keyboard_enabled to 1
    set ctrl.self_test_ok to "true"
    set ctrl.aux_enabled to "no"
    set ctrl.bat_pending to "yes"
    set ctrl.overrun to 1
    set ctrl.last_was_command to "yes"
    set ctrl.bad_state to "no"
    set sane to SimPs2Keyboard.pk_controller_sane(ctrl)
    expect sane.irq_enabled to be no
    expect sane.keyboard_enabled to be no
    expect sane.self_test_ok to be no
    expect sane.aux_enabled to be no
    expect sane.bat_pending to be no
    expect sane.overrun to be no
    expect sane.last_was_command to be no
    expect sane.bad_state to be yes
end

test "ps2-keyboard-irq: keyboard sanitizer fail-closes malformed positive boolean flags"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.caps to "yes"
    set kbd.num to 1
    set kbd.scroll to "true"
    set kbd.init to "yes"
    set kbd.failed_closed to "no"
    set kbd.self_test to 1
    set kbd.interface_ok to "yes"
    set kbd.led_pending to "yes"
    set kbd.attested to "yes"
    set kbd.bad_state to "no"
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    expect sane.caps to be no
    expect sane.num to be no
    expect sane.scroll to be no
    expect sane.init to be no
    expect sane.failed_closed to be yes
    expect sane.self_test to be no
    expect sane.interface_ok to be no
    expect sane.led_pending to be no
    expect sane.attested to be no
    expect sane.bad_state to be yes
end

test "ps2-keyboard-irq: schema rejects fractional and oversized count fields"
    import SimPs2Keyboard
    set frac to SimPs2Keyboard.controller_new()
    set frac.self_test_seq to 1.5
    expect SimPs2Keyboard.pk_controller_schema_ok(frac) to be no
    set big to SimPs2Keyboard.controller_new()
    set big.self_test_seq to 9007199254740992
    expect SimPs2Keyboard.pk_controller_schema_ok(big) to be no
    set neg to SimPs2Keyboard.controller_new()
    set neg.self_test_seq to -1
    expect SimPs2Keyboard.pk_controller_schema_ok(neg) to be no
end

test "ps2-keyboard-irq: schema rejects malformed controller arrays and record shapes"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [0, 256]
    expect SimPs2Keyboard.pk_controller_schema_ok(ctrl) to be no
    set ctrl2 to SimPs2Keyboard.controller_new()
    set ctrl2.out to [0, -1]
    expect SimPs2Keyboard.pk_controller_schema_ok(ctrl2) to be no
    set ctrl3 to SimPs2Keyboard.controller_new()
    set ctrl3.out to "abc"
    expect SimPs2Keyboard.pk_controller_schema_ok(ctrl3) to be no
    set ctrl4 to SimPs2Keyboard.controller_new()
    set ctrl4.response_flags to [yes, "no"]
    expect SimPs2Keyboard.pk_controller_schema_ok(ctrl4) to be no
    set ctrl6 to SimPs2Keyboard.controller_new()
    set ctrl6.pending to "bogus"
    expect SimPs2Keyboard.pk_controller_schema_ok(ctrl6) to be no
    expect SimPs2Keyboard.pk_is_controller("nope") to be no
    expect SimPs2Keyboard.pk_is_controller(123) to be no
    expect SimPs2Keyboard.pk_is_controller([]) to be no
end

test "ps2-keyboard-irq: deep copy isolates nested lists and records from alias mutation"
    import SimPs2Keyboard
    set original to {name: "k", nested: {arr: [1, 2, 3], inner: {x: 9}}, list: [[1], [2]]}
    set copied to SimPs2Keyboard.pk_deep_copy_value(original)
    set copied_nested_arr to copied.nested.arr
    set copied_nested_arr to [99, copied_nested_arr[1], copied_nested_arr[2]]
    set copied_nested to copied.nested
    set copied_nested.arr to copied_nested_arr
    set copied.nested to copied_nested
    set copied_list0 to copied.list[0]
    set copied_list0 to [77]
    set copied.list to [copied_list0, [2]]
    expect original.nested.arr[0] to be 1
    expect original.list[0][0] to be 1
    expect copied.nested.arr[0] to be 99
    expect copied.list[0][0] to be 77
end

test "ps2-keyboard-irq: queue sanitization bounds oversized queues and drops malformed non-text entries"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set q to []
    set i to 0
    while i < 5000
        set q to push(q, "a")
        set i to i + 1
    end
    set kbd.queue to q
    set kbd.queue_index to 0
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    expect length(sane.queue) <= 4096 to be yes
    expect sane.dropped > 0 to be yes

    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.queue to ["ok", 123, nothing, "x"]
    set kbd2.queue_index to 0
    set sane2 to SimPs2Keyboard.keyboard_sane(kbd2)
    expect sane2.queue to be ["ok", "x"]
    expect length(sane2.queue) to be 2
    expect sane2.dropped > 0 to be yes
end

test "ps2-keyboard-irq: forged checksum token is rejected by attestation checks"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set forged to healthy.controller
    set forged.self_test_token to 123456789
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(forged) to be no
    expect SimPs2Keyboard.pk_controller_attested(forged) to be no
    set sane to SimPs2Keyboard.pk_controller_sane(forged)
    expect sane.self_test_ok to be no
    expect sane.self_test_seq to be 0
    expect sane.self_test_token to be 0
end
test "ps2-keyboard-irq: attestation binds controller config flags output and mutations fail closed"
    import SimPs2Keyboard
    set base to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST).controller
    expect SimPs2Keyboard.pk_controller_attested(base) to be yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(base) to be yes
    set bad_cfg to base
    set bad_cfg.config to 17
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_cfg) to be no
    expect SimPs2Keyboard.pk_controller_attested(bad_cfg) to be no
    set sane_cfg to SimPs2Keyboard.pk_controller_sane(bad_cfg)
    expect sane_cfg.bad_state to be yes
    expect sane_cfg.self_test_ok to be no
    set cmd_cfg to SimPs2Keyboard.controller_command(bad_cfg, PS2_CMD_READ_CONFIG)
    expect cmd_cfg.ok to be no
    expect cmd_cfg.reason to be "bad_controller_state"
    expect cmd_cfg.controller.bad_state to be yes
    expect cmd_cfg.controller.self_test_ok to be no
    set read_cfg to SimPs2Keyboard.controller_read_data(bad_cfg)
    expect read_cfg.ok to be no
    expect read_cfg.reason to be "bad_controller_state"
    expect read_cfg.controller.bad_state to be yes
    set status_cfg to SimPs2Keyboard.controller_read_status(bad_cfg)
    expect status_cfg.ok to be no
    expect status_cfg.reason to be "bad_controller_state"
    set bad_irq to base
    set bad_irq.irq_enabled to yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_irq) to be no
    set bad_kbdflag to base
    set bad_kbdflag.keyboard_enabled to no
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_kbdflag) to be no
    set bad_aux to base
    set bad_aux.aux_enabled to yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_aux) to be no
    set bad_out to base
    set bad_out.out to [1, 2]
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_out) to be no
    set bad_pending to base
    set bad_pending.pending to "write_config"
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_pending) to be no
    set bad_overrun to base
    set bad_overrun.overrun to yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_overrun) to be yes
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kctrl to kbd.controller
    set kctrl.config to 17
    set bad_kbd to kbd
    set bad_kbd.controller to kctrl
    expect SimPs2Keyboard.keyboard_require_init(bad_kbd).ok to be no
    expect SimPs2Keyboard.keyboard_decode(bad_kbd, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_send(bad_kbd, 28).reason to be "bad_state"
    expect SimPs2Keyboard.keyboard_irq(bad_kbd).reason to be "bad_state"
end

test "ps2-keyboard-irq: nested wide input budget and oversized queue text are bounded"
    import SimPs2Keyboard
    set row to []
    set i to 0
    while i < 128
        set row to push(row, i)
        set i to i + 1
    end
    set nested to []
    set j to 0
    while j < 130
        set nested to push(nested, row)
        set j to j + 1
    end
    expect length(nested) to be 130
    expect SimPs2Keyboard.pk_deep_copy_value(nested) to be []
    expect SimPs2Keyboard.pk_deep_copy_value({payload: nested}) to be {}
    set deep to []
    set k to 0
    while k < 18
        set deep to [deep]
        set k to k + 1
    end
    expect SimPs2Keyboard.pk_deep_copy_value(deep) to be []
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set huge to "a"
    repeat 12 times
        set huge to huge + huge
    end
    expect length(huge) to be 4096
    set norm to SimPs2Keyboard.pk_queue_text_normalize(huge, PS2_QUEUE_ENTRY_CAP)
    expect norm.segments to be ["aaaaaaaaaaaaaaaa"]
    expect norm.dropped to be 4080
    set admitted to SimPs2Keyboard.pk_queue_admit(kbd, huge)
    expect admitted.ok to be yes
    expect admitted.keyboard.queue to be ["aaaaaaaaaaaaaaaa"]
    expect admitted.dropped to be 4080
    expect admitted.keyboard.dropped to be 4080
    expect kbd.queue to be []
    expect kbd.dropped to be 0
end

test "ps2-keyboard-irq: checksum byte helpers reject malformed inputs and preserve valid bounds"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_checksum_hash_bytes(nothing) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes("123456") to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, 1.5]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, -1]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, 256]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, "x"]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, nothing]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, yes]) to be 0
    expect SimPs2Keyboard.pk_checksum_hash_bytes([1, 2, 3, 4, 5, 6]) > 0 to be yes
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, 1, 255])) to be 3
    expect length(SimPs2Keyboard.pk_bytes_from_ints([0, 1, 256])) to be 0
end
test "ps2-keyboard-irq: sanitizers isolate aliases and account for non-text typed loss"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set bad to kbd
    set bad.queue to ["ok", 123, "x"]
    set sane to SimPs2Keyboard.keyboard_sane(bad)
    expect sane.queue to be ["ok", "x"]
    expect bad.queue to be ["ok", 123, "x"]
    expect kbd.queue to be []
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.config to 255
    set ctrl.out to [300]
    set sane_ctrl to SimPs2Keyboard.pk_controller_sane(ctrl)
    expect sane_ctrl.config to be 236
    expect sane_ctrl.out to be []
    expect ctrl.config to be 255
    expect ctrl.out to be [300]
    set typed_kbd to SimPs2Keyboard.keyboard_new()
    set typed_kbd.typed to 12345
    set typed_sane to SimPs2Keyboard.pk_typed_sane(typed_kbd)
    expect typed_sane.typed to be ""
    expect typed_sane.dropped to be 1
    expect typed_sane.overflow to be 1
    expect typed_kbd.typed to be 12345
    expect typed_kbd.dropped to be 0
    set list_kbd to SimPs2Keyboard.keyboard_new()
    set list_kbd.typed to ["x"]
    set list_sane to SimPs2Keyboard.pk_typed_sane(list_kbd)
    expect list_sane.typed to be ""
    expect list_sane.dropped to be 1
    expect list_sane.overflow to be 1
end

test "ps2-keyboard-irq: controller config-flag consistency is enforced across entry points"
    import SimPs2Keyboard
    set bad to SimPs2Keyboard.controller_new()
    set bad.config to 17
    set recv to SimPs2Keyboard.controller_receive(bad, 28)
    expect recv.ok to be yes
    expect recv.controller.config to be 0
    expect recv.controller.irq_enabled to be no
    expect recv.controller.keyboard_enabled to be yes
    expect SimPs2Keyboard.pk_controller_fast_ok(recv.controller) to be yes
    set cmd to SimPs2Keyboard.controller_command(bad, PS2_CMD_READ_CONFIG)
    expect cmd.ok to be yes
    expect cmd.controller.config to be 0
    expect SimPs2Keyboard.pk_controller_fast_ok(cmd.controller) to be yes
    set wr_cmd to SimPs2Keyboard.controller_command(bad, PS2_CMD_WRITE_CONFIG)
    set wr to SimPs2Keyboard.controller_write_data(wr_cmd.controller, 1)
    expect wr.ok to be yes
    expect wr.controller.config to be 1
    expect wr.controller.irq_enabled to be yes
    expect wr.controller.keyboard_enabled to be yes
    expect SimPs2Keyboard.pk_controller_fast_ok(wr.controller) to be yes
    set rs to SimPs2Keyboard.controller_resync(bad)
    expect rs.config to be 0
    expect SimPs2Keyboard.pk_controller_fast_ok(rs) to be yes
    set pushed to SimPs2Keyboard.controller_try_push_output(bad, 65)
    expect pushed.ok to be yes
    expect pushed.controller.config to be 0
    expect SimPs2Keyboard.pk_controller_fast_ok(pushed.controller) to be yes
    set st to SimPs2Keyboard.controller_stats(bad)
    expect st.config to be 0
    expect st.irq_enabled to be no
    expect st.keyboard_enabled to be yes
    set ds to SimPs2Keyboard.controller_read_status(bad)
    expect ds.ok to be yes
    expect ds.controller.config to be 0
    expect SimPs2Keyboard.pk_controller_fast_ok(ds.controller) to be yes
    set rd to SimPs2Keyboard.controller_read_data(bad)
    expect rd.ok to be no
    expect rd.reason to be "empty"
    expect rd.controller.config to be 0
    expect SimPs2Keyboard.pk_controller_fast_ok(rd.controller) to be yes
    set nk to SimPs2Keyboard.controller_new()
    set nk.config to 2
    set nk.aux_enabled to no
    set aux_cmd to SimPs2Keyboard.controller_command(nk, PS2_CMD_WRITE_AUX_OUT)
    expect aux_cmd.ok to be yes
    expect aux_cmd.controller.config to be 2
    expect aux_cmd.controller.aux_enabled to be yes
    expect SimPs2Keyboard.pk_controller_fast_ok(aux_cmd.controller) to be yes
    set kk to SimPs2Keyboard.controller_new()
    set kk.irq_enabled to yes
    set kk.config to 1
    set dis_cmd to SimPs2Keyboard.controller_command(kk, PS2_CMD_DISABLE_KBD)
    expect dis_cmd.ok to be yes
    expect dis_cmd.controller.config to be 17
    expect dis_cmd.controller.keyboard_enabled to be no
    set en_cmd to SimPs2Keyboard.controller_command(dis_cmd.controller, PS2_CMD_ENABLE_KBD)
    expect en_cmd.ok to be yes
    expect en_cmd.controller.config to be 1
    expect en_cmd.controller.keyboard_enabled to be yes
end
test "ps2-keyboard-irq: controller config tampering after attestation is rejected"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set st to SimPs2Keyboard.controller_command(ctrl, PS2_CMD_SELF_TEST)
    expect st.ok to be yes
    expect SimPs2Keyboard.pk_controller_attested(st.controller) to be yes
    set tampered to st.controller
    set tampered.config to 1
    expect SimPs2Keyboard.pk_controller_attested(tampered) to be no
    set read to SimPs2Keyboard.controller_read_data(tampered)
    expect read.ok to be no
    expect read.reason to be "bad_controller_state"
    expect SimPs2Keyboard.pk_controller_attested(read.controller) to be no
end

test "ps2-keyboard-irq: malformed nested copy input is bounded without unbounded expansion"
    import SimPs2Keyboard
    set wide to [1]
    repeat 17 times
        set wide to chain(wide, wide)
    end
    set nested to [wide, wide]
    expect SimPs2Keyboard.pk_copy_value_bounded(nested) to be no
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.events to nested
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    expect length(sane.events) to be 0
    expect sane.bad_state to be no
end

test "ps2-keyboard-irq: oversized queue text is pre-capped before normalization"
    import SimPs2Keyboard
    set huge to "a"
    repeat 18 times
        set huge to huge + huge
    end
    expect length(huge) > 65536 to be yes
    set res to SimPs2Keyboard.pk_queue_text_normalize(huge, 16)
    expect length(res.segments[0]) <= 16 to be yes
    expect res.dropped > 0 to be yes
end

test "ps2-keyboard-irq: malformed controller missing fields fail closed"
    import SimPs2Keyboard
    set malformed to SimPs2Keyboard.controller_read_status({kind: "i8042", out: [], response_flags: [], reads: -2, overrun: "yes", keyboard_enabled: yes})
    expect malformed.ok to be no
    expect malformed.reason to be "bad_controller_state"
    expect malformed.controller.bad_state to be yes
end

test "ps2-keyboard-irq: typed non-text coercion accounts for dropped/overflow"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.typed to 12345
    set sane to SimPs2Keyboard.pk_typed_sane(kbd)
    expect sane.typed to be ""
    expect sane.dropped to be 1
    expect sane.overflow to be 1
end

test "ps2-keyboard-irq: keyboard_sane clones mutable controller fields"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.out to [28]
    set ctrl.response_flags to [no]
    set kbd.controller to ctrl
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    set ctrl2 to kbd.controller
    set ctrl2.out to [99]
    set kbd.controller to ctrl2
    expect sane.controller.out[0] to be 28
    expect kbd.controller.out[0] to be 99
end

test "ps2-keyboard-irq: pk_bytes_eq_ct_probe uses fixed probes for valid and malformed inputs"
    import SimPs2Keyboard
    set valid to []
    set i to 0
    while i < 32
        set valid to push(valid, i)
        set i to i + 1
    end
    set eqp to SimPs2Keyboard.pk_bytes_eq_ct_probe(valid, valid)
    expect eqp.equal to be yes
    expect eqp.probes to be 32
    set difp to SimPs2Keyboard.pk_bytes_eq_ct_probe(valid, SimPs2Keyboard.pk_list_set(valid, 31, 0))
    expect difp.equal to be no
    expect difp.probes to be 32
    set badp to SimPs2Keyboard.pk_bytes_eq_ct_probe("bad", [1])
    expect badp.equal to be no
    expect badp.probes to be 32
    set lenp to SimPs2Keyboard.pk_bytes_eq_ct_probe([1.5], [1.5])
    expect lenp.equal to be no
    expect lenp.probes to be 32
    set invalidp to SimPs2Keyboard.pk_bytes_eq_ct_probe(SimPs2Keyboard.pk_list_set(valid, 3, 1.5), SimPs2Keyboard.pk_list_set(valid, 3, 1.5))
    expect invalidp.equal to be no
    expect invalidp.probes to be 32
end
test "ps2-keyboard-irq: adversarial attestation malformed controller shape and inconsistent config fail closed"
    import SimPs2Keyboard
    set fresh to SimPs2Keyboard.controller_new()
    expect SimPs2Keyboard.pk_controller_shape({kind: "i8042"}) to be no
    expect SimPs2Keyboard.pk_controller_shape({kind: "i8042", config: 0}) to be no
    expect SimPs2Keyboard.pk_controller_attest_capture({kind: "i8042"}).broken to be yes
    expect SimPs2Keyboard.pk_controller_attest_capture({kind: "i8042"}).active to be no
    set inconsistent to SimPs2Keyboard.controller_new()
    set inconsistent.config to 1
    expect SimPs2Keyboard.pk_is_controller(inconsistent) to be no
    expect SimPs2Keyboard.pk_controller_shape(inconsistent) to be no
    expect SimPs2Keyboard.pk_controller_attest_capture(inconsistent).broken to be yes
    expect SimPs2Keyboard.pk_controller_attested(inconsistent) to be no
    set self_yes_zero to SimPs2Keyboard.controller_new()
    set self_yes_zero.self_test_ok to yes
    expect SimPs2Keyboard.pk_controller_attest_capture(self_yes_zero).broken to be yes
    expect SimPs2Keyboard.pk_controller_attested(self_yes_zero) to be no
    set bad_state to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set bad_state.bad_state to yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_state) to be no
    expect SimPs2Keyboard.pk_controller_attest_capture(bad_state).active to be no
    set overrun_ctrl to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set overrun_ctrl.overrun to yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(overrun_ctrl) to be yes
    expect SimPs2Keyboard.pk_controller_attest_capture(overrun_ctrl).active to be yes
    set legacy to SimPs2Keyboard.controller_new()
    set legacy.self_test_ok to yes
    set legacy.self_test_seq to 1
    set legacy.self_test_token to SimPs2Keyboard.pk_attest_mix(1)
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(legacy) to be no
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(healthy) to be yes
    set bad_cap to SimPs2Keyboard.pk_controller_attest_capture(healthy)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_cap) to be yes
    expect length(bad_cap.tag) to be 32
    set bad_tag_byte to bad_cap.tag[31] + 1
    if bad_tag_byte > 255 then
        set bad_tag_byte to 0
    end
    set bad_cap.tag to SimPs2Keyboard.pk_list_set(bad_cap.tag, 31, bad_tag_byte)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_cap) to be no
end
test "ps2-keyboard-irq: adversarial astral and malformed text validators and scrubbers fail closed"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_text_is_ascii(nothing) to be no
    expect SimPs2Keyboard.pk_text_is_ascii(42) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe([1]) to be no
    expect SimPs2Keyboard.pk_text_printable_ascii(nothing) to be no
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(nothing) to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control(nothing) to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control("😀") to be no
    expect SimPs2Keyboard.pk_text_is_ascii("😀") to be no
    expect SimPs2Keyboard.pk_text_ascii_safe("é") to be no
    expect SimPs2Keyboard.pk_cap_text_bytes("😀a", 4) to be "😀"
    expect SimPs2Keyboard.pk_cap_text_bytes("😀a", 5) to be "😀a"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀b", 5) to be "a😀"
    set scrubbed to SimPs2Keyboard.pk_scrub_text("a😀\u0000b", 64)
    expect scrubbed.text to be "a😀b"
    expect scrubbed.dropped to be 1
    expect scrubbed.invalid to be no
    set nontext_scrub to SimPs2Keyboard.pk_scrub_text(42, 64)
    expect nontext_scrub.invalid to be yes
    expect nontext_scrub.text to be ""
    expect nontext_scrub.dropped to be 1
    set nontext_norm to SimPs2Keyboard.pk_queue_text_normalize(42, 64)
    expect nontext_norm.invalid to be yes
    expect nontext_norm.segments to be []
    expect nontext_norm.dropped to be 1
    set astral_norm to SimPs2Keyboard.pk_queue_text_normalize("😀a", 8)
    expect astral_norm.invalid to be no
    expect astral_norm.segments to be ["😀a"]
    expect SimPs2Keyboard.pk_scrub_text("😀é\u0000", 64).text to be "😀é"
end
test "ps2-keyboard-irq: adversarial clone cap clamps huge caller limits and bounded copies reject oversized shapes"
    import SimPs2Keyboard
    set shared to [1, 2, 3]
    set rec to {a: shared, b: shared, c: ["ok", {x: 7}]}
    set huge to 1000000000000000000000000000000000000
    set cloned to SimPs2Keyboard.pk_clone_value_bounded_cap(rec, huge)
    expect cloned.ok to be yes
    expect cloned.value.a to be [1, 2, 3]
    expect cloned.value.c to be ["ok", {x: 7}]
    set too_small to SimPs2Keyboard.pk_clone_value_bounded_cap(rec, 1)
    expect too_small.ok to be no
    set huge_list to [1]
    repeat 16 times
        set huge_list to chain(huge_list, huge_list)
    end
    set huge_list to push(huge_list, 1)
    expect SimPs2Keyboard.pk_clone_value_bounded_cap(huge_list, huge).ok to be no
end
test "ps2-keyboard-irq: adversarial malformed UTF-8 bytes cannot become safe text"
    import SimPs2Keyboard
    set overlong_rejected to no
    try
        set overlong to bytes_text([192, 128])
        expect SimPs2Keyboard.pk_text_has_unsafe_control(overlong) to be yes
    catch overlong_err
        set overlong_rejected to yes
    end
    expect overlong_rejected to be yes
    set surrogate_rejected to no
    try
        set surrogate to bytes_text([237, 160, 128])
        expect SimPs2Keyboard.pk_text_has_unsafe_control(surrogate) to be yes
    catch surrogate_err
        set surrogate_rejected to yes
    end
    expect surrogate_rejected to be yes
    set broken_rejected to no
    try
        set broken to bytes_text([244, 144, 128, 128])
        expect SimPs2Keyboard.pk_cap_text_bytes(broken, 16) to be ""
    catch broken_err
        set broken_rejected to yes
    end
    expect broken_rejected to be yes
end
test "ps2-keyboard-irq: adversarial failed self-test rolls back queued response and attestation"
    import SimPs2Keyboard
    set empty_ctrl to SimPs2Keyboard.controller_new()
    set empty_ctrl.self_test_ok to yes
    set empty_ctrl.self_test_seq to PS2_CHECKSUM_MSG_CAP
    set failed to SimPs2Keyboard.controller_command(empty_ctrl, PS2_CMD_SELF_TEST)
    expect failed.ok to be no
    expect failed.reason to be "bad_controller_state"
    expect failed.controller.self_test_ok to be no
    expect failed.controller.self_test_seq to be 0
    expect failed.controller.self_test_token to be 0
    expect failed.controller.self_test_tag to be []
    expect length(failed.controller.out) to be 0
    set drained to SimPs2Keyboard.controller_read_data(failed.controller)
    expect drained.ok to be no
    expect drained.reason to be "bad_controller_state"

    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set full_ctrl to kbd.controller
    set full_out to []
    set full_flags to []
    set fi to 0
    while fi < PS2_OUT_CAP
        set full_out to push(full_out, 0)
        set full_flags to push(full_flags, no)
        set fi to fi + 1
    end
    set full_ctrl.out to full_out
    set full_ctrl.response_flags to full_flags
    set full_ctrl.out_index to 0
    set overrun_cmd to SimPs2Keyboard.controller_command(full_ctrl, PS2_CMD_SELF_TEST)
    expect overrun_cmd.ok to be no
    expect overrun_cmd.reason to be "overrun"
    expect overrun_cmd.controller.self_test_ok to be no
    expect overrun_cmd.controller.self_test_seq to be 0
    expect overrun_cmd.controller.self_test_token to be 0
    expect overrun_cmd.controller.self_test_tag to be []
    expect length(overrun_cmd.controller.out) to be PS2_OUT_CAP
    expect length(overrun_cmd.controller.response_flags) to be PS2_OUT_CAP
    expect overrun_cmd.controller.out[PS2_OUT_CAP - 1] to be 0
    expect overrun_cmd.controller.out_index to be 0

    set malformed to kbd.controller
    set malformed.attest_nonce to "bad"
    set malformed_cmd to SimPs2Keyboard.controller_command(malformed, PS2_CMD_SELF_TEST)
    expect malformed_cmd.ok to be no
    expect malformed_cmd.reason to be "bad_controller_state"
    expect length(malformed_cmd.controller.out) to be 0
    expect malformed_cmd.controller.self_test_token to be 0
end

test "ps2-keyboard-irq: adversarial attestation forgery key isolation and full-length tags"
    import SimPs2Keyboard
    set one to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set two to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect one.attest_nonce is not two.attest_nonce to be yes
    expect contains(keys(one), "attest_secret") to be no
    expect contains(keys(one), "attest_nonce") to be yes
    expect contains(keys(SimPs2Keyboard.pk_controller_copy(one)), "attest_secret") to be no
    expect contains(keys(SimPs2Keyboard.keyboard_stats(SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()))), "attest_secret") to be no
    expect length(one.self_test_tag) to be 32
    expect length(two.self_test_tag) to be 32
    expect one.self_test_tag is not two.self_test_tag to be yes
    expect one.self_test_token is not two.self_test_token to be yes

    set forged_tag to one
    set ft_byte to forged_tag.self_test_tag[31] + 1
    if ft_byte > 255 then
        set ft_byte to 0
    end
    set forged_tag.self_test_tag to SimPs2Keyboard.pk_list_set(forged_tag.self_test_tag, 31, ft_byte)
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(forged_tag) to be no
    expect SimPs2Keyboard.pk_controller_attested(forged_tag) to be no

    set replayed_tag to one
    set replayed_tag.self_test_tag to two.self_test_tag
    set replayed_tag.self_test_token to two.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(replayed_tag) to be no

    set replayed_nonce to one
    set replayed_nonce.attest_nonce to two.attest_nonce
    expect SimPs2Keyboard.pk_controller_attested(replayed_nonce) to be no

    set legacy to SimPs2Keyboard.controller_new()
    set legacy.self_test_ok to yes
    set legacy.self_test_seq to 1
    set legacy.self_test_token to SimPs2Keyboard.pk_attest_mix(1)
    expect SimPs2Keyboard.pk_controller_attested(legacy) to be no

    set cap to SimPs2Keyboard.pk_controller_attest_capture(one)
    expect length(cap.tag) to be 32
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap) to be yes
    set cap_byte to cap.tag[0] + 1
    if cap_byte > 255 then
        set cap_byte to 0
    end
    set cap.tag to SimPs2Keyboard.pk_list_set(cap.tag, 0, cap_byte)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap) to be no

    set fallback to SimPs2Keyboard.pk_attest_nonce_fallback()
    expect fallback to be ""
    expect SimPs2Keyboard.pk_attest_nonce_valid(fallback) to be no
    expect length(bytes_from_text(fallback)) to be 0
    set fresh_secret to SimPs2Keyboard.pk_attest_nonce_new()
    expect SimPs2Keyboard.pk_attest_nonce_valid(fresh_secret) to be yes
    expect length(bytes_from_text(fresh_secret)) <= 64 to be yes
    expect SimPs2Keyboard.pk_self_test_token(1) to be 0
end

test "ps2-keyboard-irq: adversarial controller keyboard aliasing and COW isolation"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 29]
    set ctrl.response_flags to [no, yes]
    set ctrl.out_index to 0
    set copied to SimPs2Keyboard.pk_controller_shallow_copy(ctrl)
    set copied.out to SimPs2Keyboard.pk_list_set(copied.out, 0, 99)
    set copied.response_flags to SimPs2Keyboard.pk_list_set(copied.response_flags, 1, no)
    expect ctrl.out[0] to be 28
    expect ctrl.response_flags[1] to be yes
    set ensured to SimPs2Keyboard.pk_ensure_controller(ctrl)
    set ensured.out to SimPs2Keyboard.pk_list_set(ensured.out, 1, 77)
    expect ctrl.out[1] to be 29
    set push_ctrl to SimPs2Keyboard.controller_new()
    set pushed to SimPs2Keyboard.controller_try_push_response(push_ctrl, PS2_ACK)
    expect pushed.ok to be yes
    expect length(push_ctrl.out) to be 0
    expect length(pushed.controller.out) to be 1
    expect pushed.controller.out[0] to be PS2_ACK
    set drain_ctrl to SimPs2Keyboard.controller_new()
    set drain_ctrl.out to [28]
    set drain_ctrl.response_flags to [no]
    set drain_ctrl.out_index to 0
    set drained to SimPs2Keyboard.controller_read_data(drain_ctrl)
    expect drained.ok to be yes
    expect length(drain_ctrl.out) to be 1
    expect drain_ctrl.out_index to be 0
    expect length(drained.controller.out) to be 0

    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.queue to ["a", "b"]
    set kbd.inbox to [28]
    set kbd.events to [{name: "a", text: "a"}]
    set kcopy to SimPs2Keyboard.pk_keyboard_shallow_copy(kbd)
    set kcopy.queue to SimPs2Keyboard.pk_list_set(kcopy.queue, 0, "z")
    set kcopy.inbox to SimPs2Keyboard.pk_list_set(kcopy.inbox, 0, 99)
    set kev to kcopy.events[0]
    set kev.name to "z"
    set kcopy.events to SimPs2Keyboard.pk_list_set(kcopy.events, 0, kev)
    expect kbd.queue[0] to be "a"
    expect kbd.inbox[0] to be 28
    expect kbd.events[0].name to be "a"
    set sane to SimPs2Keyboard.keyboard_sane(kbd)
    set sane.queue to SimPs2Keyboard.pk_list_set(sane.queue, 1, "q")
    expect kbd.queue[1] to be "b"
end

test "ps2-keyboard-irq: adversarial response-flag desync clears all handshake fields"
    import SimPs2Keyboard
    set ctrl to SimPs2Keyboard.controller_new()
    set ctrl.out to [28, 29]
    set ctrl.response_flags to [no]
    set ctrl.out_index to 0
    set ctrl.bat_pending to yes
    set ctrl.pending to "write_kbd_out"
    set ctrl.inbuf to 1
    set ctrl.last_was_command to yes
    set res to SimPs2Keyboard.controller_read_data(ctrl)
    expect res.ok to be no
    expect res.reason to be "bad_controller_state"
    expect res.controller.out to be []
    expect res.controller.response_flags to be []
    expect res.controller.out_index to be 0
    expect res.controller.bat_pending to be no
    expect res.controller.pending to be ""
    expect res.controller.inbuf to be 0
    expect res.controller.last_was_command to be no
    expect SimPs2Keyboard.pk_bit_value(SimPs2Keyboard.controller_status(res.controller), 2) to be 0
end

test "ps2-keyboard-irq: adversarial astral UTF-8 scrub normalize fold and read paths"
    import SimPs2Keyboard
    set scrub to SimPs2Keyboard.pk_scrub_text("a😀b", 16)
    expect scrub.text to be "a😀b"
    expect scrub.dropped to be 0
    set dirty to SimPs2Keyboard.pk_scrub_text("a😀\u0001b", 16)
    expect dirty.text to be "a😀b"
    expect dirty.dropped to be 1
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀é", 4) to be "a"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀é", 5) to be "a😀"
    expect SimPs2Keyboard.pk_text_has_unsafe_control("a😀e") to be no
    expect SimPs2Keyboard.pk_text_has_unsafe_control("a😀\u0001") to be yes
    set norm to SimPs2Keyboard.pk_queue_text_normalize("😀é\n", 16)
    expect norm.segments[0] to be "😀é"
    expect norm.segments[1] to be "\n"
    expect norm.invalid to be no
    set folded to SimPs2Keyboard.pk_text_fold_fullwidth("\uff21😀")
    expect folded.text to be "A😀"
    expect folded.changed to be yes
    set raw to SimPs2Keyboard.keyboard_new()
    set raw.queue to ["😀x"]
    set first to SimPs2Keyboard.keyboard_read_char(raw)
    expect first.ok to be yes
    expect first.text to be "😀"
    expect first.keyboard.queue[0] to be "x"
    set second to SimPs2Keyboard.keyboard_read_char(first.keyboard)
    expect second.text to be "x"
    set raw_line to SimPs2Keyboard.keyboard_new()
    set raw_line.queue to ["😀é\n"]
    set line to SimPs2Keyboard.keyboard_read_line(raw_line)
    expect line.ok to be yes
    expect line.text to be "😀é\n"
    set long_uni to ""
    set li to 0
    while li < 64
        set long_uni to long_uni + "é😀"
        set li to li + 1
    end
    set long_scrub to SimPs2Keyboard.pk_scrub_text(long_uni, 512)
    expect long_scrub.text to be long_uni
    expect long_scrub.dropped to be 0
    set long_norm to SimPs2Keyboard.pk_queue_text_normalize(long_uni, 512)
    expect long_norm.segments[0] to be long_uni
    expect long_norm.dropped to be 0
end

test "ps2-keyboard-irq: attestation binding rejects consistently rewritten controller state"
    import SimPs2Keyboard
    set st to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST)
    expect st.ok to be yes
    set base to st.controller
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(base) to be yes
    set disabled_cfg to base
    set disabled_cfg.config to 17
    set disabled_cfg.irq_enabled to yes
    set disabled_cfg.keyboard_enabled to no
    set disabled_cfg.aux_enabled to no
    expect SimPs2Keyboard.pk_is_controller(disabled_cfg) to be yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(disabled_cfg) to be no
    expect SimPs2Keyboard.pk_controller_attested(disabled_cfg) to be no
    set quiet_cfg to base
    set quiet_cfg.config to 16
    set quiet_cfg.irq_enabled to no
    set quiet_cfg.keyboard_enabled to no
    set quiet_cfg.aux_enabled to no
    expect SimPs2Keyboard.pk_is_controller(quiet_cfg) to be yes
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(quiet_cfg) to be no
    expect SimPs2Keyboard.pk_controller_attested(quiet_cfg) to be no
    set read to SimPs2Keyboard.controller_read_data(quiet_cfg)
    expect read.ok to be no
    expect read.reason to be "bad_controller_state"
    expect read.controller.bad_state to be yes
end

test "ps2-keyboard-irq: review hardening fast crypto helpers are private while equality probes remain total"
    import SimPs2Keyboard
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    set export_tail to text.slice(source, length(source) - 6400, 6400)
    expect contains(export_tail, " pk_sha256_bytes_fast,") to be no
    expect contains(export_tail, " pk_hmac_sha256_fast,") to be no
    expect contains(export_tail, " pk_attest_fast_hashbytes,") to be no
    set valid to []
    set vi to 0
    while vi < 32
        set valid to push(valid, vi)
        set vi to vi + 1
    end
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast(valid, valid) to be yes
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast(nothing, nothing) to be no
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast("bad", "bad") to be no
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast([1], [1]) to be no
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast(valid, SimPs2Keyboard.pk_list_set(valid, 0, 1.5)) to be no
    expect SimPs2Keyboard.pk_bytes_eq_ct_fast(SimPs2Keyboard.pk_list_set(valid, 0, 1.5), SimPs2Keyboard.pk_list_set(valid, 0, 1.5)) to be no
end
test "ps2-keyboard-irq: full event buffer with non-ASCII typed text sanitizes without whole-keyboard clone loss"
    import SimPs2Keyboard
    set event to {kind: "key", code: 28, name: "a", text: "a", extended: no, shift: no, ctrl: no, alt: no, caps: no, num: no, scroll: no, raw: 28}
    set events to []
    set ei to 0
    while ei < PS2_EVENT_CAP
        set events to push(events, event)
        set ei to ei + 1
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.events to events
    set kbd.typed to "é"
    set kbd.typed_chars to 1
    set kbd.typed_bytes to 1
    set kbd.typed_ascii to yes
    set kbd.typed_verified to "é"
    set kbd.typed_verified_bytes to 1
    set kbd.typed_verified_ascii to yes
    set sane to SimPs2Keyboard.pk_typed_sane(kbd)
    expect sane.typed to be "é"
    expect sane.typed_bytes to be 2
    expect sane.typed_ascii to be no
    expect sane.typed_chars to be 1
    expect length(sane.events) to be PS2_EVENT_CAP
    expect sane.dropped to be 0
    expect sane.overflow to be 0
    expect kbd.typed_bytes to be 1
    set full to SimPs2Keyboard.pk_keyboard_sane_full(kbd)
    expect full.typed to be "é"
    expect full.typed_bytes to be 2
    expect length(full.events) to be PS2_EVENT_CAP
    expect full.dropped to be 0
    expect full.overflow to be 0
end

test "ps2-keyboard-irq: oversized name table entries are rejected before folding"
    import SimPs2Keyboard
    set huge to "x"
    repeat 17 times
        set huge to huge + huge
    end
    expect length(huge) to be 131072
    expect SimPs2Keyboard.pk_name_at([huge], 0) to be ""
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to SimPs2Keyboard.pk_list_set(kbd.set2_names, 28, huge)
    expect SimPs2Keyboard.keyboard_name(kbd, 28, no) to be ""
end

test "ps2-keyboard-irq: name table truncation and replacement report loss and fail closed"
    import SimPs2Keyboard
    set big to []
    set bi to 0
    while bi < 130
        set big to push(big, "n")
        set bi to bi + 1
    end
    set kbd to SimPs2Keyboard.keyboard_new()
    set kbd.set2_names to big
    set sane_big to SimPs2Keyboard.pk_keyboard_sane_full(kbd)
    expect length(sane_big.set2_names) to be 128
    expect sane_big.dropped > 0 to be yes
    expect sane_big.overflow > 0 to be yes
    expect sane_big.bad_state to be yes
    set kbd2 to SimPs2Keyboard.keyboard_new()
    set kbd2.set2_names to [1, 2, 3]
    set sane_nontext to SimPs2Keyboard.pk_keyboard_sane_full(kbd2)
    expect sane_nontext.set2_names[28] to be "a"
    expect sane_nontext.dropped > 0 to be yes
    expect sane_nontext.overflow > 0 to be yes
    expect sane_nontext.bad_state to be yes
    expect SimPs2Keyboard.pk_sane_name_table([1, 2]) to be ["", ""]
end

test "ps2-keyboard-irq: review hardening rejects forged controller fast paths and binds capability nonce"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set forged to healthy
    set forged.self_test_ok to yes
    set forged.self_test_tag to []
    set forged.config to 1
    set forged.irq_enabled to yes
    expect SimPs2Keyboard.pk_controller_schema_ok(forged) to be no
    expect SimPs2Keyboard.pk_controller_fast_ok(forged) to be no
    set forced to SimPs2Keyboard.pk_ensure_controller(forged)
    expect forced.self_test_ok to be no
    expect forced.self_test_tag to be []
    expect forced.bad_state to be yes
    set forged_irq to healthy
    set forged_irq.self_test_tag to []
    set forged_irq.out to [28]
    set forged_irq.response_flags to [no]
    set forged_irq.out_index to 0
    expect SimPs2Keyboard.pk_controller_schema_ok(forged_irq) to be no
    expect SimPs2Keyboard.pk_controller_fast_ok(forged_irq) to be no
    expect SimPs2Keyboard.controller_irq_line(forged_irq) to be 0
    set rep to SimPs2Keyboard.pk_controller_sane(forged_irq)
    expect rep.self_test_ok to be no
    expect rep.bad_state to be yes
    expect rep.irq_enabled to be yes
    expect rep.config to be 1

    set one to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set two to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set cap_one to SimPs2Keyboard.pk_controller_attest_capture(one)
    expect cap_one.nonce is one.attest_nonce to be yes
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap_one) to be yes
    set cap_replayed to cap_one
    set cap_replayed.nonce to two.attest_nonce
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap_replayed) to be no
    set cross_cap to SimPs2Keyboard.pk_controller_attest_capture(two)
    set cross_cap.tag to cap_one.tag
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cross_cap) to be no
    set two_cross to two
    set finished_cross to SimPs2Keyboard.pk_controller_sane(two_cross)
    expect finished_cross.self_test_ok to be yes
end

test "ps2-keyboard-irq: review hardening attestation helpers detach caller records and typed losses are bounded"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set original to healthy
    expect healthy.self_test_ok to be yes
    expect length(healthy.self_test_tag) to be 32
    set dirty to SimPs2Keyboard.controller_new()
    set dirty.self_test_ok to yes
    set dirty.self_test_seq to 1
    set dirty.config to 1
    set dirty.irq_enabled to yes
    set dirty.self_test_tag to []
    expect SimPs2Keyboard.pk_controller_attested(dirty) to be no
    set rebound to SimPs2Keyboard.pk_controller_sane(dirty)
    expect rebound.self_test_ok to be no
    expect length(rebound.self_test_tag) to be 0
    set badcap to SimPs2Keyboard.pk_controller_attest_capture(healthy)
    set badcap.tag to SimPs2Keyboard.pk_list_set(badcap.tag, 0, (badcap.tag[0] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(badcap) to be no
    expect healthy.bad_state to be no
    expect healthy.self_test_ok to be yes
    expect healthy.dropped to be 0

    set nth to SimPs2Keyboard.keyboard_new()
    set nth.typed to nothing
    set nth_sane to SimPs2Keyboard.pk_typed_sane(nth)
    expect nth_sane.typed to be ""
    expect nth_sane.dropped to be 1
    expect nth_sane.overflow to be 1
    expect nth.typed is nothing to be yes
    set listk to SimPs2Keyboard.keyboard_new()
    set listk.typed to ["a", "b", "c"]
    set list_sane to SimPs2Keyboard.pk_typed_sane(listk)
    expect list_sane.typed to be ""
    expect list_sane.dropped to be 3
    expect list_sane.overflow to be 3
    set host to collections.namedtuple(["bad key", "good"], [1, 2])
    set hcl to SimPs2Keyboard.pk_clone_value_bounded(host)
    expect hcl.ok to be no
end

test "ps2-keyboard-irq: review hardening attestation secret is memory-only and rejects file provisioning"
    import SimPs2Keyboard
    set status_before to SimPs2Keyboard.pk_attest_device_secret_status()
    expect status_before.ok to be yes
    expect status_before.storage to be "memory"
    expect status_before.external to be no
    expect contains(keys(status_before), "key_path") to be no
    expect contains(keys(status_before), "lock_path") to be no
    set fp_before to status_before.fingerprint
    set healthy_before to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(healthy_before) to be yes
    set legacy_key to "/tmp/rbos-ps2-keyboard-attest-device-v1.key"
    set legacy_lock to "/tmp/rbos-ps2-keyboard-attest-device-v1.lock"
    set wrote to no
    try
        files_write(legacy_key, "rbos-ps2-device-key-v1:" + fp_before)
        files_write(legacy_lock, "rbos-ps2-device-lock-v1:" + fp_before)
        set wrote to yes
    catch prep_err
        set wrote to no
    end
    set status_after to SimPs2Keyboard.pk_attest_device_secret_status()
    expect status_after.ok to be yes
    expect status_after.fingerprint to be fp_before
    expect status_after.storage to be "memory"
    expect status_after.external to be no
    expect SimPs2Keyboard.pk_controller_attested(healthy_before) to be yes
    set healthy_after to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(healthy_after) to be yes
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    set export_tail to text.slice(source, length(source) - 6400, 6400)
    expect contains(export_tail, " pk_attest_device_secret_reload_from,") to be no
    expect contains(export_tail, " pk_attest_device_secret_reload,") to be no
    expect contains(export_tail, " pk_attest_device_root_key,") to be no
    if wrote is yes then
        expect files_read(legacy_key) to be "rbos-ps2-device-key-v1:" + fp_before
        try
            files_delete(legacy_key)
            files_delete(legacy_lock)
        catch cleanup_err
            set cleanup_ignored to cleanup_err
        end
    end
    set status_rotated to SimPs2Keyboard.pk_attest_device_secret_status()
    expect status_rotated.ok to be yes
    expect status_rotated.fingerprint to be fp_before
    expect status_rotated.storage to be "memory"
end
test "ps2-keyboard-irq: review hardening interleaved controllers do not poison attestation caches"
    import SimPs2Keyboard
    set one to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set two to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(one) to be yes
    expect SimPs2Keyboard.pk_controller_attested(two) to be yes
    expect SimPs2Keyboard.pk_controller_attested(one) to be yes
    expect SimPs2Keyboard.pk_controller_attested(two) to be yes
    set bad_two to two
    set bad_two.self_test_tag to one.self_test_tag
    set bad_two.self_test_token to one.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(bad_two) to be no
    expect SimPs2Keyboard.pk_controller_attested(one) to be yes
    expect SimPs2Keyboard.pk_controller_attested(two) to be yes
    expect SimPs2Keyboard.pk_controller_attested(bad_two) to be no
    set bad_one to one
    set bad_one.self_test_seq to one.self_test_seq + 1
    expect SimPs2Keyboard.pk_controller_attested(bad_one) to be no
    expect SimPs2Keyboard.pk_controller_attested(two) to be yes
    set stale to one
    expect SimPs2Keyboard.pk_controller_attested(stale) to be yes
    set stale.self_test_tag to SimPs2Keyboard.pk_list_set(stale.self_test_tag, 0, (stale.self_test_tag[0] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attested(stale) to be no
    expect SimPs2Keyboard.pk_controller_attested(one) to be yes
    expect SimPs2Keyboard.pk_attest_nonce_valid("rbos-valid-nonce-0001") to be yes
    expect SimPs2Keyboard.pk_attest_nonce_valid("short") to be no
    expect SimPs2Keyboard.pk_attest_nonce_valid("rbos-valid-nonce-0001") to be yes
    expect SimPs2Keyboard.pk_attest_nonce_valid(42) to be no
    expect SimPs2Keyboard.pk_attest_nonce_valid("rbos-valid-nonce-0001") to be yes
end

test "ps2-keyboard-irq: review hardening UTF-8 cap boundary rejects malformed sequences before return"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", 3) to be "abc"
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", 16) to be "abc"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀é", 4) to be "a"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀é", 5) to be "a😀"
    expect SimPs2Keyboard.pk_cap_text_bytes("a😀é", 7) to be "a😀é"
    expect SimPs2Keyboard.pk_cap_text("é", 2) to be "é"
    set invalid_cases to [[192, 128], [224, 128, 128], [237, 160, 128], [244, 144, 128, 128], [194], [226, 130], [240, 159, 152]]
    set ci to 0
    while ci < length(invalid_cases)
        set raw to nothing
        set constructed to no
        try
            set raw to bytes_text(invalid_cases[ci])
            set constructed to yes
        catch utf8_err
            set constructed to no
        end
        if constructed is yes then
            expect SimPs2Keyboard.pk_cap_text_bytes(raw, 16) to be ""
            expect SimPs2Keyboard.pk_cap_text(raw, 16) to be ""
            expect SimPs2Keyboard.pk_text_fold_fullwidth(raw).text to be ""
            expect SimPs2Keyboard.pk_scrub_text(raw, 16).text to be ""
        end
        set ci to ci + 1
    end
end

test "ps2-keyboard-irq: review hardening record keys and exported list helpers fail closed"
    import SimPs2Keyboard
    set too_many to []
    set ti to 0
    while ti <= PS2_RECORD_KEY_CAP
        set too_many to push(too_many, "k")
        set ti to ti + 1
    end
    expect SimPs2Keyboard.pk_record_keys_safe(too_many) to be no
    expect SimPs2Keyboard.pk_record_keys_safe(["a", "b"]) to be yes
    expect SimPs2Keyboard.pk_record_keys_safe(["a", "a"]) to be no
    expect SimPs2Keyboard.pk_record_keys_safe(["bad key"]) to be no
    expect SimPs2Keyboard.pk_record_keys_safe("not-a-list") to be no
    expect SimPs2Keyboard.pk_record_keys_safe(nothing) to be no
    expect SimPs2Keyboard.pk_list_set("not-a-list", 0, 1) to be []
    expect SimPs2Keyboard.pk_list_set([1, 2], "bad-index", 9) to be [1, 2]
    expect SimPs2Keyboard.pk_list_set([1, 2], 0, 9) to be [9, 2]
    set pop_bad to SimPs2Keyboard.pk_pop("not-a-list")
    expect pop_bad.ok to be no
    expect pop_bad.reason to be "bad_list"
    expect pop_bad.items to be []
    expect SimPs2Keyboard.pk_utf8_prefix_bytes("not-bytes", 2) to be []
    expect SimPs2Keyboard.pk_utf8_step("not-bytes", 0).valid to be no
    expect SimPs2Keyboard.pk_head_list("bad", 2) to be []
    expect SimPs2Keyboard.pk_tail_list(42, 1) to be []
    expect SimPs2Keyboard.pk_requeue_list("bad", 0, []) to be []
    expect SimPs2Keyboard.pk_list_loss_count("bad", 0, 2) to be 0
end

test "ps2-keyboard-irq: review hardening schema-only and forged attestation trust artifacts fail closed"
    import SimPs2Keyboard
    set zero_tag to []
    repeat 32 times
        set zero_tag to push(zero_tag, 0)
    end
    set valid_nonce to "rbos-valid-nonce-0001"
    expect SimPs2Keyboard.pk_attest_nonce_valid(valid_nonce) to be yes
    set fake_cap to {active: yes, broken: no, tag: zero_tag, nonce: valid_nonce, ok_code: 1, seq_code: 1, token_code: 1, config_code: 1, irq_code: 1, keyboard_code: 1, aux_code: 0}
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(fake_cap) to be no
    set fake_ctrl to SimPs2Keyboard.controller_new()
    set fake_ctrl.self_test_ok to yes
    set fake_ctrl.self_test_seq to 1
    set fake_ctrl.self_test_token to 1
    set fake_ctrl.self_test_tag to zero_tag
    set fake_ctrl.attest_cap_tag to zero_tag
    set fake_ctrl.attest_seal to 7
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(fake_ctrl) to be no
    expect SimPs2Keyboard.pk_controller_attested(fake_ctrl) to be no

    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set real_cap to SimPs2Keyboard.pk_controller_attest_capture(healthy)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(real_cap) to be yes
    set bad_meta_cap to real_cap
    set bad_meta_cap.config_code to real_cap.config_code + 1
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_meta_cap) to be no
    set bad_nonce_cap to real_cap
    set bad_nonce_cap.nonce to "rbos-valid-nonce-9999"
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_nonce_cap) to be no
    set bad_tag_cap to real_cap
    set bad_tag_cap.tag to SimPs2Keyboard.pk_list_set(real_cap.tag, 17, (real_cap.tag[17] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_tag_cap) to be no

    expect SimPs2Keyboard.pk_controller_attested(healthy) to be yes
    set bad_seal to healthy
    set bad_seal.attest_seal to (healthy.attest_seal + 1) % PS2_ATTEST_SEAL_MOD
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_seal) to be no
    expect SimPs2Keyboard.pk_controller_attested(bad_seal) to be no
    set bad_cap_tag to healthy
    set bad_cap_tag.attest_cap_tag to SimPs2Keyboard.pk_list_set(healthy.attest_cap_tag, 0, (healthy.attest_cap_tag[0] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attest_fields_ok(bad_cap_tag) to be no
    expect SimPs2Keyboard.pk_controller_attested(bad_cap_tag) to be no
    set bad_self_tag to healthy
    set bad_self_tag.self_test_tag to SimPs2Keyboard.pk_list_set(healthy.self_test_tag, 31, (healthy.self_test_tag[31] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attested(bad_self_tag) to be no
    expect SimPs2Keyboard.pk_controller_attested(healthy) to be yes

    set pre_rotate to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(pre_rotate) to be yes
    set post_rotate to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(post_rotate) to be yes
    expect SimPs2Keyboard.pk_controller_attested(pre_rotate) to be yes
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    set export_tail to text.slice(source, length(source) - 6400, 6400)
    expect contains(export_tail, " pk_attest_device_secret_reload,") to be no
end

test "ps2-keyboard-irq: review hardening huge text hard bounds and numeric boundaries fail closed"
    import SimPs2Keyboard
    set over to "a"
    repeat 16 times
        set over to over + over
    end
    expect length(over) to be PS2_TYPED_CAP
    set at_cap to over
    expect SimPs2Keyboard.pk_text_is_ascii(at_cap) to be yes
    expect SimPs2Keyboard.pk_text_ascii_safe(at_cap) to be yes
    expect SimPs2Keyboard.pk_text_printable_ascii(at_cap) to be yes
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(at_cap) to be no
    expect SimPs2Keyboard.pk_text_within_bytes(at_cap, PS2_TYPED_CAP) to be yes
    set over to over + "b"
    expect length(over) to be PS2_TEXT_HARD_CAP + 1
    expect SimPs2Keyboard.pk_text_is_ascii(over) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe(over) to be no
    expect SimPs2Keyboard.pk_text_printable_ascii(over) to be no
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(over) to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control(over) to be yes
    expect SimPs2Keyboard.pk_text_within_bytes(over, PS2_TYPED_CAP) to be no
    expect SimPs2Keyboard.pk_text_loss_count(over) to be PS2_TEXT_HARD_CAP + 1
    expect SimPs2Keyboard.pk_cap_text_bytes(over, 16) to be "aaaaaaaaaaaaaaaa"
    expect length(SimPs2Keyboard.pk_cap_text_bytes(over, 16)) to be 16
    set over_norm to SimPs2Keyboard.pk_queue_text_normalize(over, 16)
    expect over_norm.segments to be ["aaaaaaaaaaaaaaaa"]
    expect over_norm.dropped to be 65521
    set over_scrub to SimPs2Keyboard.pk_scrub_text(over, 16)
    expect over_scrub.text to be "aaaaaaaaaaaaaaaa"
    expect over_scrub.dropped to be 65521

    set inf_rejected to no
    try
        set inf_val to 1e309
        expect SimPs2Keyboard.pk_is_count(inf_val) to be no
    catch inf_err
        set inf_rejected to yes
    end
    expect inf_rejected to be yes
    set nan_rejected to no
    try
        set nan_val to 0 / 0
        expect SimPs2Keyboard.pk_is_nan(nan_val) to be yes
        expect SimPs2Keyboard.pk_is_count(nan_val) to be no
    catch nan_err
        set nan_rejected to yes
    end
    expect nan_rejected to be yes
    set huge_num to 1e308
    set neg_huge to 0 - 1e308
    expect SimPs2Keyboard.pk_is_count(huge_num) to be no
    expect SimPs2Keyboard.pk_is_count(neg_huge) to be no
    expect SimPs2Keyboard.pk_ensure_count(huge_num) to be 0
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", huge_num) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", neg_huge) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", nothing) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", 1.5) to be ""
    expect SimPs2Keyboard.pk_cap_text_bytes("abc", 0) to be ""
    expect SimPs2Keyboard.pk_scrub_text("éé", nothing).dropped to be 4
    expect SimPs2Keyboard.pk_queue_text_normalize(over, huge_num).dropped to be 65537
    expect SimPs2Keyboard.pk_text_within_bytes(over, huge_num) to be no
    expect SimPs2Keyboard.pk_text_within_bytes(nothing, 16) to be no
    expect SimPs2Keyboard.pk_text_is_ascii(nothing) to be no
    expect SimPs2Keyboard.pk_text_ascii_safe(nothing) to be no
    expect SimPs2Keyboard.pk_text_printable_ascii(nothing) to be no
    expect SimPs2Keyboard.pk_text_has_forbidden_ascii_control(nothing) to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control(nothing) to be yes
end

test "ps2-keyboard-irq: review hardening multibyte typed byte loss and append overflow accounting"
    import SimPs2Keyboard
    set multi to "é"
    repeat 15 times
        set multi to multi + multi
    end
    set multi_over to multi + "é"
    expect length(bytes_from_text(multi_over)) to be PS2_TYPED_CAP + 2
    set over_kbd to SimPs2Keyboard.keyboard_new()
    set over_kbd.typed to multi_over
    set over_kbd.typed_chars to length(multi_over)
    set over_kbd.typed_bytes to length(bytes_from_text(multi_over))
    set over_kbd.typed_ascii to no
    set over_kbd.typed_verified to multi_over
    set over_kbd.typed_verified_bytes to length(bytes_from_text(multi_over))
    set over_kbd.typed_verified_ascii to no
    set over_sane to SimPs2Keyboard.pk_typed_sane(over_kbd)
    expect over_sane.typed_chars to be 32768
    expect over_sane.typed_bytes to be PS2_TYPED_CAP
    expect over_sane.typed_ascii to be no
    expect over_sane.dropped to be 2
    expect over_sane.overflow to be 0

    set near to "a"
    repeat 16 times
        set near to near + near
    end
    set near to text.slice(near, 0, PS2_TYPED_CAP - 1)
    set near_kbd to SimPs2Keyboard.keyboard_new()
    set near_kbd.typed to near
    set near_kbd.typed_chars to length(near)
    set near_kbd.typed_bytes to length(near)
    set near_kbd.typed_ascii to yes
    set near_kbd.typed_verified to near
    set near_kbd.typed_verified_bytes to length(near)
    set near_kbd.typed_verified_ascii to yes
    set near_app to SimPs2Keyboard.pk_typed_append(near_kbd, "é")
    expect near_app.typed to be near
    expect near_app.typed_bytes to be PS2_TYPED_CAP - 1
    expect near_app.typed_chars to be length(near)
    expect near_app.overflow to be 2
    expect near_app.dropped to be 2
end
test "ps2-keyboard-irq: review hardening malformed UTF-8 and unsafe text fail closed without throwing"
    import SimPs2Keyboard
    set rejected_overlong to no
    try
        set bad_text to bytes_text([192, 128])
    catch malformed_err
        set rejected_overlong to yes
    end
    expect rejected_overlong to be yes
    set rejected_truncated to no
    try
        set bad_text2 to bytes_text([226, 130])
    catch trunc_err
        set rejected_truncated to yes
    end
    expect rejected_truncated to be yes
    set control_text to bytes_text([97, 1, 98, 10])
    expect SimPs2Keyboard.pk_text_has_unsafe_control(control_text) to be yes
    expect SimPs2Keyboard.pk_queue_entry_clean(control_text) to be no
    set split to SimPs2Keyboard.pk_utf8_split_first("éx")
    expect split.char to be "é"
    expect split.rest to be "x"
    expect SimPs2Keyboard.pk_utf8_split_first("éx").char is not "" to be yes
    set normalized to SimPs2Keyboard.pk_queue_text_normalize(control_text, 16)
    expect normalized.dropped > 0 to be yes
    set scrubbed to SimPs2Keyboard.pk_scrub_text(control_text, 16)
    expect scrubbed.dropped > 0 to be yes
    expect SimPs2Keyboard.pk_text_has_unsafe_control(scrubbed.text) to be no
end

test "ps2-keyboard-irq: review hardening single byte desync with irq high stays failed closed"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ctrl to kbd.controller
    set ctrl.out to [28]
    set ctrl.response_flags to []
    set ctrl.out_index to 0
    set ctrl.irq_level to 1
    set kbd.controller to ctrl
    set res to SimPs2Keyboard.keyboard_irq(kbd)
    expect res.ok to be no
    expect res.reason to be "bad_controller_state"
    expect res.keyboard.failed_closed to be yes
    set ch to SimPs2Keyboard.keyboard_read_char(res.keyboard)
    expect ch.ok to be no
    expect ch.reason to be "fail_closed"
    set line to SimPs2Keyboard.keyboard_read_line(res.keyboard)
    expect line.ok to be no
    expect line.reason to be "fail_closed"
end

test "ps2-keyboard-irq: review hardening drain loop terminates on malformed occupied output"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set big_inbox to []
    set bi to 0
    while bi < 64
        set big_inbox to push(big_inbox, 28)
        set bi to bi + 1
    end
    set kbd.inbox to big_inbox
    set res to SimPs2Keyboard.keyboard_irq(kbd)
    expect res.keyboard.inbox to be []
    expect res.count >= 0 to be yes
    set stuck to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set sctrl to stuck.controller
    set sctrl.out to [28, 99, 100]
    set sctrl.response_flags to []
    set sctrl.out_index to 0
    set sctrl.irq_level to 1
    set stuck.controller to sctrl
    set stuck.inbox to [28, 30]
    set sres to SimPs2Keyboard.keyboard_irq(stuck)
    expect sres.ok to be no
    expect sres.keyboard.inbox to be []
    expect sres.keyboard.failed_closed to be yes
    expect sres.keyboard.controller.out to be []
    expect sres.keyboard.controller.dropped > 0 to be yes
end

test "ps2-keyboard-irq: review hardening read_char re-clamps after sanitizer shrinks queue"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set big_queue to []
    set qi to 0
    while qi < PS2_QUEUE_CAP + 8
        set big_queue to push(big_queue, "a")
        set qi to qi + 1
    end
    set kbd.queue to big_queue
    set kbd.queue_index to length(big_queue) - 1
    set ch to SimPs2Keyboard.keyboard_read_char(kbd)
    expect length(ch.keyboard.queue) <= PS2_QUEUE_CAP to be yes
    expect ch.keyboard.dropped > 0 to be yes
    expect ch.keyboard.queue_index <= length(ch.keyboard.queue) to be yes
    expect is_text(ch.text) to be yes
end

test "ps2-keyboard-irq: review hardening read_line accounts dropped UTF-8 bytes not characters"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set unit to "éééééééé"
    expect length(bytes_from_text(unit)) to be 16
    set queue to []
    set qi to 0
    while qi < 300
        set queue to push(queue, unit)
        set qi to qi + 1
    end
    set queue to push(queue, "\n")
    set kbd.queue to queue
    set kbd.queue_index to 0
    set res to SimPs2Keyboard.keyboard_read_line(kbd)
    expect res.ok to be yes
    expect res.truncated to be yes
    expect length(bytes_from_text(res.text)) <= PS2_QUEUE_CAP to be yes
    expect res.keyboard.dropped to be 706
    expect res.keyboard.queue to be []
end

test "ps2-keyboard-irq: review hardening set 1 exhaustive byte decode stays bounded"
    import SimPs2Keyboard
    set i to 0
    while i < 256
        set kbd to SimPs2Keyboard.keyboard_new_set(1)
        set r to SimPs2Keyboard.keyboard_decode(kbd, i)
        expect r.ok to be yes
        expect is_text(r.reason) to be yes
        expect r.keyboard.scancode_set to be 1
        expect length(r.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(r.keyboard.events) <= PS2_EVENT_CAP to be yes
        expect length(r.keyboard.inbox) <= PS2_KBD_INBOX_CAP to be yes
        expect r.keyboard.queue_index >= 0 to be yes
        expect r.keyboard.queue_index <= length(r.keyboard.queue) to be yes
        expect length(r.events) <= 1 to be yes
        if r.event is nothing then
            expect length(r.events) to be 0
            expect r.text to be ""
        else
            expect length(r.events) to be 1
            expect r.event.scan_set to be 1
            expect r.events[0].name to be r.event.name
            expect r.events[0].scan_set to be 1
        end
        set i to i + 1
    end
    set cur to SimPs2Keyboard.keyboard_new_set(1)
    set j to 0
    while j < 256
        set prev_dropped to cur.dropped
        set decoded to SimPs2Keyboard.keyboard_decode(cur, j)
        expect decoded.ok to be yes
        expect decoded.keyboard.scancode_set to be 1
        expect length(decoded.keyboard.queue) <= PS2_QUEUE_CAP to be yes
        expect length(decoded.events) <= 1 to be yes
        expect decoded.keyboard.dropped >= prev_dropped to be yes
        set cur to decoded.keyboard
        set j to j + 1
    end
end

test "ps2-keyboard-irq: review hardening malformed hmac and oversized seal tags fail closed"
    import SimPs2Keyboard
    set valid_key to []
    set i to 0
    while i < 32
        set valid_key to push(valid_key, i)
        set i to i + 1
    end
    set valid_msg to [1, 2, 3]
    expect length(SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, valid_msg)) to be 32
    expect SimPs2Keyboard.pk_attest_fast_hmac32([], valid_msg) to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32("key", valid_msg) to be []
    set short_key to SimPs2Keyboard.pk_head_list(valid_key, 31)
    expect SimPs2Keyboard.pk_attest_fast_hmac32(short_key, valid_msg) to be []
    set bad_key_neg to SimPs2Keyboard.pk_list_set(valid_key, 0, -1)
    expect SimPs2Keyboard.pk_attest_fast_hmac32(bad_key_neg, valid_msg) to be []
    set bad_key_high to SimPs2Keyboard.pk_list_set(valid_key, 0, 256)
    expect SimPs2Keyboard.pk_attest_fast_hmac32(bad_key_high, valid_msg) to be []
    set bad_key_float to SimPs2Keyboard.pk_list_set(valid_key, 0, 1.5)
    expect SimPs2Keyboard.pk_attest_fast_hmac32(bad_key_float, valid_msg) to be []
    set bad_key_text to SimPs2Keyboard.pk_list_set(valid_key, 0, "x")
    expect SimPs2Keyboard.pk_attest_fast_hmac32(bad_key_text, valid_msg) to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, "msg") to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, [1, -1]) to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, [1, 256]) to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, [1, 1.5]) to be []
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, [1, "x"]) to be []
    set huge_msg to [0]
    repeat 16 times
        set huge_msg to chain(huge_msg, huge_msg)
    end
    expect length(huge_msg) > PS2_SHA256_MSG_CAP - 64 to be yes
    expect SimPs2Keyboard.pk_attest_fast_hmac32(valid_key, huge_msg) to be []
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_is_count(SimPs2Keyboard.pk_controller_seal_for(healthy)) to be yes
    set huge_tag to []
    set ti to 0
    while ti < 5000
        set huge_tag to push(huge_tag, 0)
        set ti to ti + 1
    end
    set big_self to healthy
    set big_self.self_test_tag to huge_tag
    expect SimPs2Keyboard.pk_controller_seal_for(big_self) to be -1
    expect SimPs2Keyboard.pk_controller_attested(big_self) to be no
    set big_cap to healthy
    set big_cap.attest_cap_tag to huge_tag
    expect SimPs2Keyboard.pk_controller_seal_for(big_cap) to be -1
    expect SimPs2Keyboard.pk_controller_attested(big_cap) to be no
    set bad_tag_bytes to healthy
    set bad_tag_bytes.self_test_tag to SimPs2Keyboard.pk_list_set(bad_tag_bytes.self_test_tag, 5, 999)
    expect SimPs2Keyboard.pk_controller_seal_for(bad_tag_bytes) to be -1
    expect SimPs2Keyboard.pk_controller_attested(bad_tag_bytes) to be no
end

test "ps2-keyboard-irq: review hardening inactive capability is rejected and authenticated"
    import SimPs2Keyboard
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(healthy) to be yes
    set cap to SimPs2Keyboard.pk_controller_attest_capture(healthy)
    expect cap.active to be yes
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap) to be yes
    set inactive to cap
    set inactive.active to no
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(inactive) to be no
    expect SimPs2Keyboard.pk_controller_attest_cap_matches_state(inactive, healthy) to be no
    set broken to cap
    set broken.broken to yes
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(broken) to be no
    expect SimPs2Keyboard.pk_controller_attest_cap_matches_state(broken, healthy) to be no
    set finished to SimPs2Keyboard.pk_controller_attest_finish(healthy, inactive)
    expect finished.bad_state to be yes
    expect SimPs2Keyboard.pk_controller_attested(finished) to be no
end

test "ps2-keyboard-irq: review hardening malformed pending and response flags fail closed"
    import SimPs2Keyboard
    set pending_ctrl to SimPs2Keyboard.controller_new()
    set pending_ctrl.pending to 42
    set pending_ctrl.dropped to 0
    expect SimPs2Keyboard.pk_controller_schema_ok(pending_ctrl) to be no
    set psane to SimPs2Keyboard.pk_controller_sane(pending_ctrl)
    expect psane.pending to be ""
    expect psane.bad_state to be yes
    expect psane.dropped >= 1 to be yes
    set list_pending to SimPs2Keyboard.controller_new()
    set list_pending.pending to ["write_config"]
    set lsane to SimPs2Keyboard.pk_controller_sane(list_pending)
    expect lsane.pending to be ""
    expect lsane.bad_state to be yes
    expect lsane.dropped >= 1 to be yes
    set flags_ctrl to SimPs2Keyboard.controller_new()
    set flags_ctrl.out to [28]
    set flags_ctrl.response_flags to [1]
    set flags_ctrl.dropped to 0
    expect SimPs2Keyboard.pk_controller_schema_ok(flags_ctrl) to be no
    set fsane to SimPs2Keyboard.pk_controller_sane(flags_ctrl)
    expect fsane.bad_state to be yes
    expect fsane.dropped >= 1 to be yes
    expect fsane.overrun to be yes
    expect fsane.response_flags to be [no]
    set fread to SimPs2Keyboard.controller_read_data(flags_ctrl)
    expect fread.ok to be no
    expect fread.reason to be "bad_controller_state"
end

test "ps2-keyboard-irq: review hardening queue fast path rejects controls and malformed bytes"
    import SimPs2Keyboard
    set tab_entry to bytes_text([97, 9, 98])
    expect SimPs2Keyboard.pk_queue_entry_clean(tab_entry) to be yes
    set ctrl_entry to bytes_text([97, 1, 98])
    expect SimPs2Keyboard.pk_queue_entry_clean(ctrl_entry) to be no
    set del_entry to bytes_text([97, 127, 98])
    expect SimPs2Keyboard.pk_queue_entry_clean(del_entry) to be no
    set nl_entry to bytes_text([97, 10, 98])
    expect SimPs2Keyboard.pk_queue_entry_clean(nl_entry) to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("a\u202eb") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("a\u0000b") to be no
    set malformed_cases to [[128], [255], [192, 128], [224, 128, 128], [237, 160, 128], [244, 144, 128, 128], [226, 130]]
    set mi to 0
    while mi < length(malformed_cases)
        set crafted to nothing
        set built to no
        try
            set crafted to bytes_text(malformed_cases[mi])
            set built to yes
        catch malformed_err
            set built to no
        end
        if built is yes then
            expect SimPs2Keyboard.pk_queue_entry_clean(crafted) to be no
            set bad_norm to SimPs2Keyboard.pk_queue_text_normalize(crafted, 16)
            expect bad_norm.invalid to be yes
            expect bad_norm.dropped > 0 to be yes
            set bad_scrub to SimPs2Keyboard.pk_scrub_text(crafted, 16)
            expect bad_scrub.invalid to be yes
            expect bad_scrub.text to be ""
            set bad_fold to SimPs2Keyboard.pk_text_fold_fullwidth(crafted)
            expect bad_fold.invalid to be yes
            expect bad_fold.text to be ""
        end
        set mi to mi + 1
    end
end

test "ps2-keyboard-irq: review hardening long multibyte fold truncation and real byte accounting"
    import SimPs2Keyboard
    set emoji_block to "😀"
    repeat 14 times
        set emoji_block to emoji_block + emoji_block
    end
    set over_emoji to emoji_block + "😀"
    expect length(bytes_from_text(over_emoji)) to be PS2_TYPED_CAP + 4
    set folded to SimPs2Keyboard.pk_text_fold_fullwidth(over_emoji)
    expect folded.truncated to be yes
    expect folded.dropped to be 4
    expect length(bytes_from_text(folded.text)) to be PS2_TYPED_CAP
    set normalized to SimPs2Keyboard.pk_queue_text_normalize(over_emoji, PS2_TYPED_CAP)
    expect normalized.invalid to be no
    expect normalized.truncated to be yes
    expect normalized.dropped to be 4
    expect length(bytes_from_text(normalized.segments[0])) to be PS2_TYPED_CAP
    set scrubbed to SimPs2Keyboard.pk_scrub_text(over_emoji, PS2_TYPED_CAP)
    expect scrubbed.invalid to be no
    expect scrubbed.truncated to be yes
    expect scrubbed.dropped to be 4
    expect length(bytes_from_text(scrubbed.text)) to be PS2_TYPED_CAP
    set huge_emoji to emoji_block
    repeat 3 times
        set huge_emoji to huge_emoji + huge_emoji
    end
    set huge_emoji to huge_emoji + "😀"
    expect length(huge_emoji) to be PS2_TEXT_MEASURE_CHARS + 1
    expect length(bytes_from_text(huge_emoji)) to be 524292
    expect SimPs2Keyboard.pk_text_measure_bytes(huge_emoji) to be 524292
    expect SimPs2Keyboard.pk_text_loss_count(huge_emoji) to be 524292
end

test "ps2-keyboard-irq: review hardening fullwidth control and bidi normalization account drops"
    import SimPs2Keyboard
    set raw to "\uff21\u3000a\u202eb\u0001"
    set norm to SimPs2Keyboard.pk_queue_text_normalize(raw, 16)
    expect norm.normalized to be yes
    expect norm.invalid to be no
    expect norm.truncated to be yes
    expect norm.dropped to be 2
    expect norm.segments to be ["A ab"]
    set scrubbed to SimPs2Keyboard.pk_scrub_text(raw, 16)
    expect scrubbed.invalid to be no
    expect scrubbed.dropped to be 2
    expect scrubbed.text to be "A ab"
    set bidi_only to SimPs2Keyboard.pk_queue_text_normalize("\u202e", 16)
    expect bidi_only.invalid to be no
    expect bidi_only.dropped to be 1
    expect bidi_only.segments to be [""]
    expect SimPs2Keyboard.pk_queue_entry_clean("\uff21") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("\u3000") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean("\u202e") to be no
    expect SimPs2Keyboard.pk_queue_entry_clean(raw) to be no
end

test "ps2-keyboard-irq: review hardening requeue list validates every element and caps safely"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 1, [0, 1]) to be [0, 1, 3]
    expect SimPs2Keyboard.pk_requeue_list([2, "x"], 0, [0, 1]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, [0, {bad: yes}]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, [0, 1.5]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, [0, nothing]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, yes], 0, [0]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, [0, -1]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, [0, 256]) to be []
    expect SimPs2Keyboard.pk_requeue_list("bad", 0, [0]) to be []
    expect SimPs2Keyboard.pk_requeue_list([2, 3], 0, "bad") to be []
    set big_replay to []
    repeat PS2_REPLAY_BUF_CAP + 8 times
        set big_replay to push(big_replay, 30)
    end
    expect length(SimPs2Keyboard.pk_requeue_list([28], 0, big_replay)) to be PS2_REPLAY_BUF_CAP
    set bad_big_replay to push(big_replay, "tail-bad")
    expect SimPs2Keyboard.pk_requeue_list([28], 0, bad_big_replay) to be []
    set big_pending to []
    repeat PS2_REPLAY_CAP + 8 times
        set big_pending to push(big_pending, 31)
    end
    set bad_big_pending to push(big_pending, {bad: yes})
    expect SimPs2Keyboard.pk_requeue_list(bad_big_pending, 0, [0]) to be []
    set inf_rejected to no
    try
        set inf_val to 1e309
        expect SimPs2Keyboard.pk_requeue_list([28, inf_val], 0, [0]) to be []
        expect SimPs2Keyboard.pk_is_byte(inf_val) to be no
        expect SimPs2Keyboard.pk_valid_mask(inf_val) to be no
    catch inf_err
        set inf_rejected to yes
    end
    expect inf_rejected to be yes
end

test "ps2-keyboard-irq: review hardening malformed keyboard records sanitize on read and sane paths"
    import SimPs2Keyboard
    set kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set kbd.queue to [{kind: "ps2-keyboard"}, "\u0001bad", "\u007f", "ok"]
    set kbd.queue_index to 0
    set first to SimPs2Keyboard.keyboard_read_char(kbd)
    expect first.ok to be no
    expect first.reason to be "bad_queue_entry"
    expect first.keyboard.dropped > 0 to be yes
    set messy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set messy.queue to [{bad: yes}, "\u0001x", "\u007fy", "a\u202eb", "ok\n"]
    set messy.queue_index to 0
    set sane to SimPs2Keyboard.keyboard_sane(messy)
    expect sane.dropped > 0 to be yes
    set qi to 0
    while qi < length(sane.queue)
        expect SimPs2Keyboard.pk_queue_entry_clean(sane.queue[qi]) to be yes
        set qi to qi + 1
    end
    set bad_typed to SimPs2Keyboard.keyboard_new()
    set bad_typed.typed to {bad: yes}
    set bad_typed.typed_chars to 1
    set bad_typed.typed_bytes to "x"
    set bad_typed.typed_ascii to yes
    set bad_typed.typed_verified to {bad: yes}
    set bad_typed.typed_verified_bytes to 1
    set bad_typed.typed_verified_ascii to yes
    set typed_sane to SimPs2Keyboard.pk_typed_sane(bad_typed)
    expect typed_sane.typed to be ""
    expect typed_sane.typed_bytes to be 0
    expect typed_sane.dropped > 0 to be yes
end

test "ps2-keyboard-irq: review hardening hmac tag tamper replay and constant time comparison"
    import SimPs2Keyboard
    set key to []
    set ki to 0
    while ki < 32
        set key to push(key, ki)
        set ki to ki + 1
    end
    set msg to [1, 2, 3, 4]
    set tag to SimPs2Keyboard.pk_attest_fast_hmac32(key, msg)
    expect length(tag) to be 32
    expect SimPs2Keyboard.pk_attest_tag_eq(tag, tag) to be yes
    set tampered_tag to SimPs2Keyboard.pk_list_set(tag, 31, (tag[31] + 1) % 256)
    expect SimPs2Keyboard.pk_attest_tag_eq(tag, tampered_tag) to be no
    expect SimPs2Keyboard.pk_attest_tag_eq(tag, SimPs2Keyboard.pk_head_list(tag, 31)) to be no
    expect SimPs2Keyboard.pk_attest_tag_eq(nothing, tag) to be no
    expect SimPs2Keyboard.pk_attest_tag_eq(tag, SimPs2Keyboard.pk_list_set(tag, 0, 1.5)) to be no
    set bytes_eq to SimPs2Keyboard.pk_bytes_eq_ct_probe(tag, tag)
    expect bytes_eq.equal to be yes
    expect bytes_eq.probes to be 32
    set bytes_diff to SimPs2Keyboard.pk_bytes_eq_ct_probe(tag, tampered_tag)
    expect bytes_diff.equal to be no
    expect bytes_diff.probes to be 32
    set bytes_bad to SimPs2Keyboard.pk_bytes_eq_ct_probe(tag, SimPs2Keyboard.pk_list_set(tag, 0, nothing))
    expect bytes_bad.equal to be no
    expect bytes_bad.probes to be 32
    set count_eq to SimPs2Keyboard.pk_count_eq_ct_probe(123, 123)
    expect count_eq.equal to be yes
    set count_diff to SimPs2Keyboard.pk_count_eq_ct_probe(123, 124)
    expect count_diff.equal to be no
    expect SimPs2Keyboard.pk_count_eq_ct(123, 123) to be yes
    expect SimPs2Keyboard.pk_count_eq_ct(123, 124) to be no
    set one to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set two to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    expect SimPs2Keyboard.pk_controller_attested(one) to be yes
    set cap_one to SimPs2Keyboard.pk_controller_attest_capture(one)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(cap_one) to be yes
    set replayed_cap to cap_one
    set replayed_cap.nonce to two.attest_nonce
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(replayed_cap) to be no
    set bad_cap to cap_one
    set bad_cap.tag to SimPs2Keyboard.pk_list_set(cap_one.tag, 7, (cap_one.tag[7] + 1) % 256)
    expect SimPs2Keyboard.pk_controller_attest_cap_ok(bad_cap) to be no
    set replayed_ctrl to one
    set replayed_ctrl.self_test_tag to two.self_test_tag
    expect SimPs2Keyboard.pk_controller_attested(replayed_ctrl) to be no
    set replayed_token to one
    set replayed_token.self_test_token to two.self_test_token
    expect SimPs2Keyboard.pk_controller_attested(replayed_token) to be no
end

test "ps2-keyboard-irq: review hardening head and tail list caps never return oversized sources"
    import SimPs2Keyboard
    set big to [7]
    repeat 16 times
        set big to chain(big, big)
    end
    expect length(big) to be PS2_COPY_LIST_CAP
    set over to chain(big, [1, 2, 3, 4, 5, 6, 7, 8, 9])
    expect length(over) to be PS2_COPY_LIST_CAP + 9
    set hcap to SimPs2Keyboard.pk_head_list(over, PS2_COPY_LIST_CAP + 100)
    expect length(hcap) to be PS2_COPY_LIST_CAP
    expect hcap[0] to be 7
    expect hcap[PS2_COPY_LIST_CAP - 1] to be 7
    expect length(SimPs2Keyboard.pk_head_list(over, 10)) to be 10
    set tzero to SimPs2Keyboard.pk_tail_list(over, 0)
    expect length(tzero) to be PS2_COPY_LIST_CAP
    expect length(SimPs2Keyboard.pk_tail_list(over, 1)) to be PS2_COPY_LIST_CAP
    expect length(SimPs2Keyboard.pk_tail_list(over, 9)) to be PS2_COPY_LIST_CAP
    set ttail to SimPs2Keyboard.pk_tail_list(over, PS2_COPY_LIST_CAP + 9)
    expect length(ttail) to be 0
    expect SimPs2Keyboard.pk_head_list(nothing, 2) to be []
    expect SimPs2Keyboard.pk_tail_list(nothing, 2) to be []
end

test "ps2-keyboard-irq: review hardening sanitizer fast paths reject forged and non-record inputs"
    import SimPs2Keyboard
    expect SimPs2Keyboard.pk_typed_fast_ok(nothing) to be no
    expect SimPs2Keyboard.pk_typed_fast_ok("bad") to be no
    expect SimPs2Keyboard.pk_typed_fast_ok({kind: "ps2-keyboard", typed: "ok"}) to be no
    set typed_none to SimPs2Keyboard.pk_typed_sane(nothing)
    expect typed_none.kind to be "ps2-keyboard"
    expect typed_none.bad_state to be yes
    set pause_none to SimPs2Keyboard.pk_pause_sane(nothing)
    expect pause_none.kind to be "ps2-keyboard"
    expect pause_none.bad_state to be yes
    set pause_bad to SimPs2Keyboard.pk_pause_sane("bad")
    expect pause_bad.bad_state to be yes
    set queue_none to SimPs2Keyboard.pk_queue_sanitize_entry(nothing, 0)
    expect queue_none.kind to be "ps2-keyboard"
    expect queue_none.bad_state to be yes
    set queue_bad to SimPs2Keyboard.pk_queue_sanitize_entry({kind: "bad"}, 0)
    expect queue_bad.bad_state to be yes
    expect SimPs2Keyboard.pk_queue_pending(nothing) to be 0
    expect SimPs2Keyboard.pk_queue_drop_head(nothing, 1).bad_state to be yes
    expect SimPs2Keyboard.pk_queue_compact(nothing).bad_state to be yes

    set wrong_kind to SimPs2Keyboard.keyboard_new()
    set wrong_kind.kind to "other"
    set wrong_kind.typed to "ok"
    set wrong_kind.typed_chars to 2
    set wrong_kind.typed_bytes to 2
    set wrong_kind.typed_ascii to yes
    set wrong_kind.typed_verified to "ok"
    set wrong_kind.typed_verified_bytes to 2
    set wrong_kind.typed_verified_ascii to yes
    set wk_sane to SimPs2Keyboard.pk_typed_sane(wrong_kind)
    expect wk_sane.kind to be "ps2-keyboard"
    expect wk_sane.bad_state to be yes

    set bad_ctrl to SimPs2Keyboard.keyboard_new()
    set bad_ctrl.controller to "not-a-controller"
    set bad_ctrl.typed to "ok"
    set bad_ctrl.typed_chars to 2
    set bad_ctrl.typed_bytes to 2
    set bad_ctrl.typed_ascii to yes
    set bad_ctrl.typed_verified to "ok"
    set bad_ctrl.typed_verified_bytes to 2
    set bad_ctrl.typed_verified_ascii to yes
    set bc_sane to SimPs2Keyboard.pk_typed_sane(bad_ctrl)
    expect bc_sane.controller.kind to be "i8042"
    expect bc_sane.bad_state to be yes

    set bad_set to SimPs2Keyboard.keyboard_new()
    set bad_set.scancode_set to 9
    set bs_sane to SimPs2Keyboard.pk_typed_sane(bad_set)
    expect bs_sane.scancode_set to be 2
    expect bs_sane.set_error to be yes

    set huge_num to 1e308
    expect SimPs2Keyboard.pk_is_byte(huge_num) to be no
    expect SimPs2Keyboard.pk_is_byte(0 - huge_num) to be no
    expect SimPs2Keyboard.pk_valid_mask(huge_num) to be no
    expect SimPs2Keyboard.pk_valid_mask(0 - huge_num) to be no
    expect SimPs2Keyboard.pk_valid_bit_index(huge_num) to be no

    set malformed_cases to [[128], [129], [233], [255], [192, 128]]
    set mi to 0
    while mi < length(malformed_cases)
        set crafted to nothing
        set built to no
        try
            set crafted to bytes_text(malformed_cases[mi])
            set built to yes
        catch malformed_err
            set built to no
        end
        if built is yes then
            expect SimPs2Keyboard.pk_queue_entry_clean(crafted) to be no
            expect SimPs2Keyboard.pk_text_has_unsafe_control(crafted) to be yes
            expect SimPs2Keyboard.pk_scrub_text(crafted, 16).invalid to be yes
            expect SimPs2Keyboard.pk_queue_text_normalize(crafted, 16).invalid to be yes
            expect SimPs2Keyboard.pk_text_fold_fullwidth(crafted).invalid to be yes
        end
        set mi to mi + 1
    end
end

test "ps2-keyboard-irq: read_line partial propagates damage and saturated drop counters"
    import SimPs2Keyboard
    set malformed to SimPs2Keyboard.keyboard_new()
    set malformed.queue to ["a", 7]
    set partial to SimPs2Keyboard.keyboard_read_line(malformed)
    expect partial.ok to be no
    expect partial.reason to be "partial"
    expect partial.truncated to be yes
    expect partial.keyboard.dropped to be 1
    set saturated to SimPs2Keyboard.keyboard_new()
    set saturated.queue to ["a", 7]
    set saturated.dropped to PS2_MASK_CAP
    set sat_partial to SimPs2Keyboard.keyboard_read_line(saturated)
    expect sat_partial.ok to be no
    expect sat_partial.reason to be "partial"
    expect sat_partial.truncated to be yes
    expect sat_partial.keyboard.dropped to be PS2_MASK_CAP
    set sat_line_kbd to SimPs2Keyboard.keyboard_new()
    set sat_line_kbd.queue to ["a", 7, "\n"]
    set sat_line_kbd.dropped to PS2_MASK_CAP
    set sat_line to SimPs2Keyboard.keyboard_read_line(sat_line_kbd)
    expect sat_line.ok to be yes
    expect sat_line.text to be "a\n"
    expect sat_line.truncated to be yes
    expect sat_line.keyboard.dropped to be PS2_MASK_CAP
end

test "ps2-keyboard-irq: self-test token helper requires verified controller evidence"
    import SimPs2Keyboard
    set one to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST).controller
    set two to SimPs2Keyboard.controller_command(SimPs2Keyboard.controller_new(), PS2_CMD_SELF_TEST).controller
    expect one.self_test_token > 0 to be yes
    expect two.self_test_token > 0 to be yes
    expect SimPs2Keyboard.pk_self_test_token(one) to be one.self_test_token
    expect SimPs2Keyboard.pk_self_test_token(two) to be two.self_test_token
    expect SimPs2Keyboard.pk_self_test_token(one) is not SimPs2Keyboard.pk_self_test_token(two) to be yes
    set forged to one
    set forged.self_test_token to SimPs2Keyboard.pk_attest_mix(one.self_test_seq)
    expect SimPs2Keyboard.pk_self_test_token(forged) to be 0
    set bad_nonce to one
    set bad_nonce.attest_nonce to "forged-but-valid-shaped-nonce"
    expect SimPs2Keyboard.pk_self_test_token(bad_nonce) to be 0
    set bad_state to one
    set bad_state.bad_state to yes
    expect SimPs2Keyboard.pk_self_test_token(bad_state) to be 0
    expect SimPs2Keyboard.pk_self_test_token(one.self_test_seq) to be 0
end

test "ps2-keyboard-irq: device key entropy fails closed on weak or repeated OS tokens"
    import SimPs2Keyboard
    set tokens to [
        "00000000-0000-4000-8000-000000000001",
        "00000000-0000-4000-8000-000000000002",
        "00000000-0000-4000-8000-000000000003",
        "00000000-0000-4000-8000-000000000004",
        "00000000-0000-4000-8000-000000000005",
        "00000000-0000-4000-8000-000000000006",
        "00000000-0000-4000-8000-000000000007",
        "00000000-0000-4000-8000-000000000008"
    ]
    set key_a to SimPs2Keyboard.pk_attest_device_key_from_entropy(tokens)
    expect length(key_a) to be 32
    set changed to []
    set idx to 0
    while idx < length(tokens)
        if idx is 7 then
            set changed to push(changed, "00000000-0000-4000-8000-000000000009")
        else
            set changed to push(changed, tokens[idx])
        end
        set idx to idx + 1
    end
    set key_b to SimPs2Keyboard.pk_attest_device_key_from_entropy(changed)
    expect length(key_b) to be 32
    expect SimPs2Keyboard.pk_attest_tag_eq(key_a, key_b) to be no
    set repeated to []
    repeat 8 times
        set repeated to push(repeated, "00000000-0000-4000-8000-000000000001")
    end
    expect length(SimPs2Keyboard.pk_attest_device_key_from_entropy(repeated)) to be 0
    set weak to []
    set idx to 0
    while idx < 8
        set tail to idx + 1
        set weak to push(weak, "00000000-0000-1000-8000-00000000000" + to_text(tail))
        set idx to idx + 1
    end
    expect length(SimPs2Keyboard.pk_attest_device_key_from_entropy(weak)) to be 0
    set malformed to []
    set idx to 0
    while idx < 8
        set tail to idx + 1
        set malformed to push(malformed, "ZZZZZZZZ-0000-4000-8000-00000000000" + to_text(tail))
        set idx to idx + 1
    end
    expect length(SimPs2Keyboard.pk_attest_device_key_from_entropy(malformed)) to be 0
    expect length(SimPs2Keyboard.pk_attest_device_key_from_entropy(take(tokens, 7))) to be 0
    expect SimPs2Keyboard.pk_attest_entropy_token_ok(tokens[0]) to be yes
    expect SimPs2Keyboard.pk_attest_entropy_token_ok("00000000-0000-4000-8000-00000000000g") to be no
    expect SimPs2Keyboard.pk_os_csprng_token() is not "" to be yes
end

test "ps2-keyboard-irq: device secret fingerprint mismatch and unauthenticated reload fail closed"
    import SimPs2Keyboard
    set tokens to [
        "00000000-0000-4000-8000-000000000001",
        "00000000-0000-4000-8000-000000000002",
        "00000000-0000-4000-8000-000000000003",
        "00000000-0000-4000-8000-000000000004",
        "00000000-0000-4000-8000-000000000005",
        "00000000-0000-4000-8000-000000000006",
        "00000000-0000-4000-8000-000000000007",
        "00000000-0000-4000-8000-000000000008"
    ]
    set key to SimPs2Keyboard.pk_attest_device_key_from_entropy(tokens)
    set fp_bytes to SimPs2Keyboard.pk_attest_device_fingerprint_bytes(key)
    set fp_hex to SimPs2Keyboard.pk_attest_device_hex_encode(fp_bytes)
    expect SimPs2Keyboard.pk_attest_device_secret_pair_ok(key, fp_hex) to be yes
    set tampered_fp to "00" + text.slice(fp_hex, 2, 62)
    expect SimPs2Keyboard.pk_attest_device_secret_pair_ok(key, tampered_fp) to be no
    set tampered_key to SimPs2Keyboard.pk_list_set(key, 0, (key[0] + 1) % 256)
    expect SimPs2Keyboard.pk_attest_device_secret_pair_ok(tampered_key, fp_hex) to be no
    expect SimPs2Keyboard.pk_attest_device_secret_pair_ok(key, "zz") to be no
    set before to SimPs2Keyboard.pk_attest_device_secret_status()
    expect before.ok to be yes
    set healthy to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()).controller
    set reloaded to SimPs2Keyboard.pk_attest_device_secret_reload()
    expect reloaded.ok to be no
    expect reloaded.reason to be "reload_unauthorized"
    set after to SimPs2Keyboard.pk_attest_device_secret_status()
    expect after.ok to be yes
    expect after.fingerprint to be before.fingerprint
    expect SimPs2Keyboard.pk_controller_attested(healthy) to be yes
    set source to ""
    try
        set source to files_read("src/ps2_keyboard.rb")
    catch read_root_err
        set source to files_read("sim/src/ps2_keyboard.rb")
    end
    expect contains(source, "uuid.generate()") to be no
end

test "ps2-keyboard-irq: review hardening clear_buffer drains controller IRQ and deferred LEDs with attestation"
    import SimPs2Keyboard
    set cb_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set cb_ctrl to cb_kbd.controller
    set cb_ctrl.out to [30]
    set cb_ctrl.response_flags to [no]
    set cb_ctrl.out_index to 0
    set cb_ctrl.pending to "set_leds"
    set cb_ctrl.inbuf to 1
    set cb_ctrl.bat_pending to yes
    set cb_ctrl.irq_enabled to yes
    set cb_ctrl.keyboard_enabled to yes
    set cb_ctrl.irq_level to 1
    set cb_ctrl.last_was_command to yes
    set cb_kbd.controller to cb_ctrl
    set cb_kbd.inbox to [42, 43, 44]
    set cb_kbd.queue to ["queued"]
    set cb_kbd.queue_index to 0
    set cb_kbd.typed to "typed"
    set cb_kbd.typed_chars to 5
    set cb_kbd.typed_bytes to 5
    set cb_kbd.typed_verified to "typed"
    set cb_kbd.typed_verified_bytes to 5
    set cb_kbd.events to [{kind: "key", name: "a"}]
    set cb_kbd.led_pending to yes
    set cb_kbd.caps to yes
    set cb_dropped_before to cb_kbd.dropped
    set cb_writes_before to cb_kbd.led_writes
    set cb_token_before to cb_kbd.attest_token
    expect SimPs2Keyboard.controller_pending_output(cb_kbd.controller) to be 2
    expect SimPs2Keyboard.keyboard_has_irq(cb_kbd) to be 1
    expect SimPs2Keyboard.pk_controller_attested(cb_kbd.controller) to be yes
    set cb_cleared to SimPs2Keyboard.keyboard_clear_buffer(cb_kbd)
    expect cb_cleared.dropped to be cb_dropped_before + 5
    expect cb_cleared.controller.out to be []
    expect cb_cleared.controller.response_flags to be []
    expect cb_cleared.controller.out_index to be 0
    expect cb_cleared.controller.pending to be ""
    expect cb_cleared.controller.inbuf to be 0
    expect cb_cleared.controller.bat_pending to be no
    expect cb_cleared.controller.overrun to be no
    expect cb_cleared.controller.irq_level to be 0
    expect cb_cleared.controller.last_was_command to be no
    expect SimPs2Keyboard.controller_pending_output(cb_cleared.controller) to be 0
    expect SimPs2Keyboard.controller_irq_line(cb_cleared.controller) to be 0
    expect SimPs2Keyboard.keyboard_has_irq(cb_cleared) to be 0
    expect cb_cleared.inbox to be []
    expect cb_cleared.queue to be []
    expect cb_cleared.typed to be ""
    expect cb_cleared.typed_chars to be 0
    expect cb_cleared.typed_bytes to be 0
    expect cb_cleared.typed_verified to be ""
    expect cb_cleared.events to be []
    expect cb_cleared.last_event to be nothing
    expect cb_cleared.led_pending to be no
    expect cb_cleared.leds to be KBD_LED_CAPS
    expect cb_cleared.led_writes to be cb_writes_before + 1
    expect cb_cleared.attested to be yes
    expect SimPs2Keyboard.pk_controller_attested(cb_cleared.controller) to be yes
    expect cb_cleared.attest_token to be cb_token_before
    expect cb_cleared.attest_token to be SimPs2Keyboard.pk_self_test_token(cb_cleared.controller)
    expect cb_cleared.attest_token > 0 to be yes
end

test "ps2-keyboard-irq: review hardening typed append accounts malformed UTF-8 and truncated sequence loss"
    import SimPs2Keyboard
    set ma_near to "a"
    repeat 16 times
        set ma_near to ma_near + ma_near
    end
    set ma_near to text.slice(ma_near, 0, PS2_TYPED_CAP - 2)
    set ma_kbd to SimPs2Keyboard.keyboard_new()
    set ma_kbd.typed to ma_near
    set ma_kbd.typed_chars to length(ma_near)
    set ma_kbd.typed_bytes to length(ma_near)
    set ma_kbd.typed_ascii to yes
    set ma_kbd.typed_verified to ma_near
    set ma_kbd.typed_verified_bytes to length(ma_near)
    set ma_kbd.typed_verified_ascii to yes
    set ma_app to SimPs2Keyboard.pk_typed_append(ma_kbd, "😀")
    expect ma_app.typed to be ma_near
    expect ma_app.typed_bytes to be PS2_TYPED_CAP - 2
    expect ma_app.overflow to be 4
    expect ma_app.dropped to be 4
    set ma_near2 to "a"
    repeat 16 times
        set ma_near2 to ma_near2 + ma_near2
    end
    set ma_near2 to text.slice(ma_near2, 0, PS2_TYPED_CAP - 1)
    set ma_kbd2 to SimPs2Keyboard.keyboard_new()
    set ma_kbd2.typed to ma_near2
    set ma_kbd2.typed_chars to length(ma_near2)
    set ma_kbd2.typed_bytes to length(ma_near2)
    set ma_kbd2.typed_ascii to yes
    set ma_kbd2.typed_verified to ma_near2
    set ma_kbd2.typed_verified_bytes to length(ma_near2)
    set ma_kbd2.typed_verified_ascii to yes
    set ma_app2 to SimPs2Keyboard.pk_typed_append(ma_kbd2, "é")
    expect ma_app2.typed to be ma_near2
    expect ma_app2.typed_bytes to be PS2_TYPED_CAP - 1
    expect ma_app2.overflow to be 2
    expect ma_app2.dropped to be 2
    set ma_cases to [[192, 128], [226, 130], [128], [237, 160, 128], [244, 144, 128, 128]]
    set ma_i to 0
    while ma_i < length(ma_cases)
        set ma_built to no
        try
            set ma_bad to bytes_text(ma_cases[ma_i])
            set ma_built to yes
            set ma_bad_kbd to SimPs2Keyboard.keyboard_new()
            set ma_bad_res to SimPs2Keyboard.pk_typed_append(ma_bad_kbd, ma_bad)
            expect ma_bad_res.typed to be ""
            expect ma_bad_res.dropped >= 1 to be yes
            expect ma_bad_res.overflow >= 1 to be yes
        catch ma_err
            expect ma_built to be no
        end
        set ma_i to ma_i + 1
    end
end

test "ps2-keyboard-irq: review hardening queue admit failure schema matches success fields"
    import SimPs2Keyboard
    set qa_required to ["ok", "keyboard", "evicted", "overflowed", "dropped", "reason"]
    set qa_bad to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), 42)
    expect keys(qa_bad) to be qa_required
    expect qa_bad.ok to be no
    expect qa_bad.evicted to be no
    expect qa_bad.overflowed to be no
    expect qa_bad.dropped to be 0
    expect qa_bad.reason to be "bad_text"
    set qa_nil to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_new(), nothing)
    expect keys(qa_nil) to be qa_required
    expect qa_nil.overflowed to be no
    expect qa_nil.reason to be "bad_text"
    set qa_closed_kbd to SimPs2Keyboard.keyboard_new()
    set qa_closed_kbd.failed_closed to yes
    set qa_closed_kbd.queue to ["keep"]
    set qa_closed_kbd.typed to "keep"
    set qa_closed_kbd.dropped to 0
    set qa_closed to SimPs2Keyboard.pk_queue_admit(qa_closed_kbd, "x")
    expect keys(qa_closed) to be qa_required
    expect qa_closed.ok to be no
    expect qa_closed.evicted to be no
    expect qa_closed.overflowed to be no
    expect qa_closed.dropped to be 1
    expect qa_closed.reason to be "fail_closed"
    expect qa_closed.keyboard.queue to be ["keep"]
    expect qa_closed.keyboard.typed to be "keep"
    set qa_badset_kbd to SimPs2Keyboard.keyboard_new()
    set qa_badset_kbd.scancode_set to 3
    set qa_badset_kbd.queue to ["keep"]
    set qa_badset_kbd.dropped to 0
    set qa_badset to SimPs2Keyboard.pk_queue_admit(qa_badset_kbd, "x")
    expect keys(qa_badset) to be qa_required
    expect qa_badset.ok to be no
    expect qa_badset.evicted to be no
    expect qa_badset.overflowed to be no
    expect qa_badset.dropped to be 1
    expect qa_badset.reason to be "bad_scancode_set"
    set qa_ok to SimPs2Keyboard.pk_queue_admit(SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new()), "ok")
    expect keys(qa_ok) to be qa_required
    expect qa_ok.ok to be yes
    expect qa_ok.evicted to be no
    expect qa_ok.overflowed to be no
    expect qa_ok.reason to be "ok"
end

test "ps2-keyboard-irq: review hardening numeric predicates reject NaN infinities negative zero subnormals and unsafe integers"
    import SimPs2Keyboard
    set adv_subnormal to to_number("5e-324")
    expect is_number(adv_subnormal) to be yes
    expect adv_subnormal > 0 to be yes
    expect SimPs2Keyboard.pk_is_nan(adv_subnormal) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_subnormal) to be no
    set adv_subnormal_neg to to_number("-5e-324")
    expect adv_subnormal_neg < 0 to be yes
    expect SimPs2Keyboard.pk_is_nan(adv_subnormal_neg) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_subnormal_neg) to be no
    set adv_max_sub to to_number("2.2250738585072014e-308")
    expect adv_max_sub > 0 to be yes
    expect SimPs2Keyboard.pk_is_nan(adv_max_sub) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_max_sub) to be no
    set adv_neg_zero to to_number("-0.0")
    expect adv_neg_zero is 0 to be yes
    expect SimPs2Keyboard.pk_is_nan(adv_neg_zero) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_neg_zero) to be yes
    set adv_neg_zero2 to 0 - 0.0
    expect SimPs2Keyboard.pk_is_nan(adv_neg_zero2) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_neg_zero2) to be yes
    set adv_big to 9007199254740992
    expect SimPs2Keyboard.pk_is_nan(adv_big) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_big) to be no
    expect SimPs2Keyboard.pk_is_count(adv_big) to be no
    set adv_big_odd to 9007199254740993
    expect SimPs2Keyboard.pk_is_nan(adv_big_odd) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_big_odd) to be no
    expect SimPs2Keyboard.pk_is_count(adv_big_odd) to be no
    set adv_big_text to to_number("9007199254740993")
    expect SimPs2Keyboard.pk_is_nan(adv_big_text) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_big_text) to be no
    expect SimPs2Keyboard.pk_is_count(adv_big_text) to be no
    set adv_big_neg to 0 - 9007199254740993
    expect SimPs2Keyboard.pk_is_nan(adv_big_neg) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_big_neg) to be no
    set adv_huge to 1e308
    expect SimPs2Keyboard.pk_is_nan(adv_huge) to be no
    expect SimPs2Keyboard.pk_is_byte(adv_huge) to be no
    expect SimPs2Keyboard.pk_is_count(adv_huge) to be no
    expect SimPs2Keyboard.pk_is_byte(0) to be yes
    expect SimPs2Keyboard.pk_is_byte(0.0) to be yes
    expect SimPs2Keyboard.pk_is_byte(255.0) to be yes
    expect SimPs2Keyboard.pk_is_byte(255.0000001) to be no
    expect SimPs2Keyboard.pk_is_byte(256.0) to be no
    expect SimPs2Keyboard.pk_is_nan(0.0) to be no
    expect SimPs2Keyboard.pk_is_nan(255.0) to be no
    expect SimPs2Keyboard.pk_is_nan("NaN") to be no
    expect SimPs2Keyboard.pk_is_nan(nothing) to be no
    expect SimPs2Keyboard.pk_is_nan(yes) to be no
    expect SimPs2Keyboard.pk_is_nan([1]) to be no
    expect SimPs2Keyboard.pk_is_nan({v: 1}) to be no
    set adv_nan_lit_rejected to no
    try
        set adv_nan_lit to to_number("NaN")
        expect SimPs2Keyboard.pk_is_nan(adv_nan_lit) to be yes
        expect SimPs2Keyboard.pk_is_byte(adv_nan_lit) to be no
    catch adv_nan_lit_err
        set adv_nan_lit_rejected to yes
    end
    expect adv_nan_lit_rejected to be yes
    set adv_inf_lit_rejected to no
    try
        set adv_inf_lit to to_number("Infinity")
        expect SimPs2Keyboard.pk_is_nan(adv_inf_lit) to be no
        expect SimPs2Keyboard.pk_is_byte(adv_inf_lit) to be no
    catch adv_inf_lit_err
        set adv_inf_lit_rejected to yes
    end
    expect adv_inf_lit_rejected to be yes
    set adv_ninf_lit_rejected to no
    try
        set adv_ninf_lit to to_number("-Infinity")
        expect SimPs2Keyboard.pk_is_nan(adv_ninf_lit) to be no
        expect SimPs2Keyboard.pk_is_byte(adv_ninf_lit) to be no
    catch adv_ninf_lit_err
        set adv_ninf_lit_rejected to yes
    end
    expect adv_ninf_lit_rejected to be yes
    set adv_nan_arith_rejected to no
    try
        set adv_nan_arith to 0 / 0
        expect SimPs2Keyboard.pk_is_nan(adv_nan_arith) to be yes
        expect SimPs2Keyboard.pk_is_byte(adv_nan_arith) to be no
    catch adv_nan_arith_err
        set adv_nan_arith_rejected to yes
    end
    expect adv_nan_arith_rejected to be yes
    set adv_inf_rejected to no
    try
        set adv_inf to 1e309
        expect SimPs2Keyboard.pk_is_nan(adv_inf) to be no
        expect SimPs2Keyboard.pk_is_byte(adv_inf) to be no
    catch adv_inf_err
        set adv_inf_rejected to yes
    end
    expect adv_inf_rejected to be yes
    set adv_inf_mul_rejected to no
    try
        set adv_inf_mul to 1e308 * 10
        expect SimPs2Keyboard.pk_is_nan(adv_inf_mul) to be no
        expect SimPs2Keyboard.pk_is_byte(adv_inf_mul) to be no
    catch adv_inf_mul_err
        set adv_inf_mul_rejected to yes
    end
    expect adv_inf_mul_rejected to be yes
    set adv_ninf_mul_rejected to no
    try
        set adv_ninf_mul to (0 - 1e308) * 10
        expect SimPs2Keyboard.pk_is_nan(adv_ninf_mul) to be no
        expect SimPs2Keyboard.pk_is_byte(adv_ninf_mul) to be no
    catch adv_ninf_mul_err
        set adv_ninf_mul_rejected to yes
    end
    expect adv_ninf_mul_rejected to be yes
end

test "ps2-keyboard-irq: review hardening keyboard_init requires verified controller attestation"
    import SimPs2Keyboard
    set ki_ok to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    expect ki_ok.init to be yes
    expect ki_ok.attested to be yes
    expect ki_ok.failed_closed to be no
    expect SimPs2Keyboard.pk_controller_attested(ki_ok.controller) to be yes
    set ki_token to SimPs2Keyboard.pk_self_test_token(ki_ok.controller)
    expect ki_token > 0 to be yes
    expect ki_ok.attest_token to be ki_token
    set ki_tok_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ki_tok_ctrl to ki_tok_kbd.controller
    set ki_tok_ctrl.self_test_token to ki_tok_ctrl.self_test_token + 1
    set ki_tok_kbd.controller to ki_tok_ctrl
    set ki_tok_res to SimPs2Keyboard.keyboard_init(ki_tok_kbd)
    expect ki_tok_res.init to be no
    expect ki_tok_res.failed_closed to be yes
    expect ki_tok_res.attested to be no
    expect ki_tok_res.attest_token to be 0
    expect ki_tok_res.init_reason is not "ok" to be yes
    expect contains(["bad_controller_state", "attestation"], ki_tok_res.init_reason) to be yes
    set ki_tag_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ki_tag_ctrl to ki_tag_kbd.controller
    set ki_tag to ki_tag_ctrl.self_test_tag
    set ki_tag_byte to ki_tag[0] + 1
    if ki_tag_byte > 255 then
        set ki_tag_byte to 0
    end
    set ki_tag to SimPs2Keyboard.pk_list_set(ki_tag, 0, ki_tag_byte)
    set ki_tag_ctrl.self_test_tag to ki_tag
    set ki_tag_kbd.controller to ki_tag_ctrl
    set ki_tag_res to SimPs2Keyboard.keyboard_init(ki_tag_kbd)
    expect ki_tag_res.init to be no
    expect ki_tag_res.failed_closed to be yes
    expect ki_tag_res.attested to be no
    expect ki_tag_res.attest_token to be 0
    expect contains(["bad_controller_state", "attestation"], ki_tag_res.init_reason) to be yes
    set ki_cap_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ki_cap_ctrl to ki_cap_kbd.controller
    set ki_cap_tag to ki_cap_ctrl.attest_cap_tag
    set ki_cap_byte to ki_cap_tag[0] + 1
    if ki_cap_byte > 255 then
        set ki_cap_byte to 0
    end
    set ki_cap_tag to SimPs2Keyboard.pk_list_set(ki_cap_tag, 0, ki_cap_byte)
    set ki_cap_ctrl.attest_cap_tag to ki_cap_tag
    set ki_cap_kbd.controller to ki_cap_ctrl
    set ki_cap_res to SimPs2Keyboard.keyboard_init(ki_cap_kbd)
    expect ki_cap_res.init to be no
    expect ki_cap_res.failed_closed to be yes
    expect ki_cap_res.attested to be no
    expect ki_cap_res.attest_token to be 0
    expect contains(["bad_controller_state", "attestation"], ki_cap_res.init_reason) to be yes
    set ki_seal_kbd to SimPs2Keyboard.keyboard_init(SimPs2Keyboard.keyboard_new())
    set ki_seal_ctrl to ki_seal_kbd.controller
    set ki_seal_ctrl.attest_seal to ki_seal_ctrl.attest_seal + 1
    set ki_seal_kbd.controller to ki_seal_ctrl
    set ki_seal_res to SimPs2Keyboard.keyboard_init(ki_seal_kbd)
    expect ki_seal_res.init to be no
    expect ki_seal_res.failed_closed to be yes
    expect ki_seal_res.attested to be no
    expect ki_seal_res.attest_token to be 0
    expect contains(["bad_controller_state", "attestation"], ki_seal_res.init_reason) to be yes
end
