// Loaded into the app only while the player runs it: what the app prints goes to PLAY_OUT/app.log,
// and what it or the system writes to stderr to PLAY_OUT/app-errors.log.
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

static void send(int from, const char *folder, const char *name) {
	char path[1024];
	snprintf(path, sizeof path, "%s/%s", folder, name);
	int file = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0644);
	if (file < 0) return;
	dup2(file, from);
	close(file);
}

__attribute__((constructor)) static void start(void) {
	const char *folder = getenv("PLAY_OUT");
	if (!folder) return;
	send(1, folder, "app.log");
	send(2, folder, "app-errors.log");
	setvbuf(stdout, NULL, _IOLBF, 0);
}
