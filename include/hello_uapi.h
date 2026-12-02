/* Shared by the kernel module and the userspace example. */
#ifndef HELLO_UAPI_H
#define HELLO_UAPI_H

#define HELLO_DEVICE_NAME "hello"
/* Bytes stored in the kernel, including the terminating NUL. */
#define HELLO_MESSAGE_MAX 256

#endif
