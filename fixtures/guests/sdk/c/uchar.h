#pragma once
#include <_all.h>
_C_BEGIN
size_t mbrtoc16(char16_t *, const char *, size_t, mbstate_t *); size_t c16rtomb(char *, char16_t, mbstate_t *); size_t mbrtoc32(char32_t *, const char *, size_t, mbstate_t *); size_t c32rtomb(char *, char32_t, mbstate_t *);
_C_END
