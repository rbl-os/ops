.text
.global uaccess_smap_probe
.type uaccess_smap_probe, @function
uaccess_smap_probe:
    movb (%rdi), %al
.global uaccess_smap_probe_resume
uaccess_smap_probe_resume:
    ret
.size uaccess_smap_probe, . - uaccess_smap_probe

.section .note.GNU-stack,"",@progbits
