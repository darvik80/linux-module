// SPDX-License-Identifier: GPL-2.0
/*
 * Out-of-tree module with a misc device at /dev/hello.
 * Userspace reads and replaces a single message.
 */
#include <linux/fs.h>
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/moduleparam.h>
#include <linux/mutex.h>
#include <linux/uaccess.h>

#include "hello_uapi.h"

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Kernel message device /dev/hello for Ubuntu WSL");
MODULE_VERSION("1.1");

static char *greeting = "hello from WSL";
module_param(greeting, charp, 0644);
MODULE_PARM_DESC(greeting, "Initial message returned by /dev/" HELLO_DEVICE_NAME);

static char message[HELLO_MESSAGE_MAX];
static size_t message_len;
static DEFINE_MUTEX(message_lock);

static ssize_t hello_read(struct file *file, char __user *buf, size_t len, loff_t *ppos)
{
	ssize_t ret;

	mutex_lock(&message_lock);
	ret = simple_read_from_buffer(buf, len, ppos, message, message_len);
	mutex_unlock(&message_lock);
	return ret;
}

static ssize_t hello_write(struct file *file, const char __user *buf, size_t len, loff_t *ppos)
{
	char tmp[HELLO_MESSAGE_MAX];
	size_t stored = len;

	if (len == 0 || len >= HELLO_MESSAGE_MAX)
		return -EINVAL;
	if (copy_from_user(tmp, buf, len))
		return -EFAULT;

	if (tmp[stored - 1] == '\n')
		stored--;
	tmp[stored] = '\0';

	mutex_lock(&message_lock);
	memcpy(message, tmp, stored + 1);
	message_len = stored;
	mutex_unlock(&message_lock);

	*ppos = 0;
	pr_info("new message: \"%s\"\n", message);
	return len;
}

static const struct file_operations hello_fops = {
	.owner = THIS_MODULE,
	.read = hello_read,
	.write = hello_write,
	.llseek = default_llseek,
};

static struct miscdevice hello_misc = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = HELLO_DEVICE_NAME,
	.fops = &hello_fops,
	.mode = 0666,
};

static int __init hello_init(void)
{
	ssize_t copied;
	int ret;

	copied = strscpy(message, greeting, sizeof(message));
	if (copied < 0)
		message_len = sizeof(message) - 1;
	else
		message_len = copied;

	ret = misc_register(&hello_misc);
	if (ret) {
		pr_err("hello: misc_register failed: %d\n", ret);
		return ret;
	}

	pr_info("hello: /dev/%s ready, greeting=\"%s\"\n", HELLO_DEVICE_NAME, message);
	return 0;
}

static void __exit hello_exit(void)
{
	misc_deregister(&hello_misc);
	pr_info("hello: unloaded\n");
}

module_init(hello_init);
module_exit(hello_exit);
