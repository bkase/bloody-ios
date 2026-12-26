#pragma once
#include <_all.h>
struct sched_param { int sched_priority; char __opaque[4]; };
_C_BEGIN
int sched_yield(void);
_C_END
