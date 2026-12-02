#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "hello_uapi.h"

int main(int argc, char **argv)
{
	char buf[HELLO_MESSAGE_MAX];
	const char *path = "/dev/" HELLO_DEVICE_NAME;
	ssize_t n;
	int fd;

	if (argc > 2) {
		fprintf(stderr, "usage: %s [message]\n", argv[0]);
		return 1;
	}

	fd = open(path, O_RDWR);
	if (fd < 0) {
		fprintf(stderr, "не удалось открыть %s (%s)\n", path, strerror(errno));
		fprintf(stderr, "загрузите модуль, чтобы появилось /dev/%s\n", HELLO_DEVICE_NAME);
		return 1;
	}

	if (argc == 2) {
		size_t len = strlen(argv[1]);

		if (len == 0 || len >= HELLO_MESSAGE_MAX) {
			fprintf(stderr, "длина сообщения: 1..%d байт\n", HELLO_MESSAGE_MAX - 1);
			close(fd);
			return 1;
		}
		n = write(fd, argv[1], len);
		if (n < 0) {
			perror("write");
			close(fd);
			return 1;
		}
		if (lseek(fd, 0, SEEK_SET) < 0) {
			perror("lseek");
			close(fd);
			return 1;
		}
	}

	n = read(fd, buf, sizeof(buf) - 1);
	if (n < 0) {
		perror("read");
		close(fd);
		return 1;
	}
	buf[n] = '\0';
	fputs(buf, stdout);
	if (n == 0 || buf[n - 1] != '\n')
		fputc('\n', stdout);

	close(fd);
	return 0;
}
