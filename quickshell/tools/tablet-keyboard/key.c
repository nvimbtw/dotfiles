#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

#include "virtual-keyboard.h"

static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *manager;

static void global(void *data, struct wl_registry *registry, uint32_t name,
                   const char *interface, uint32_t version)
{
    if (!seat && strcmp(interface, wl_seat_interface.name) == 0)
        seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
    if (!manager && strcmp(interface, zwp_virtual_keyboard_manager_v1_interface.name) == 0)
        manager = wl_registry_bind(registry, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
}

static void global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
}

static xkb_mod_mask_t modifier(struct xkb_keymap *map, const char *name)
{
    xkb_mod_index_t index = xkb_keymap_mod_get_index(map, name);
    return index == XKB_MOD_INVALID ? 0 : (xkb_mod_mask_t)1 << index;
}

typedef struct {
    xkb_keycode_t code;
    xkb_mod_mask_t mods;
    xkb_layout_index_t group;
} Key;

static Key find_key(struct xkb_keymap *map, xkb_keysym_t symbol, xkb_layout_index_t preferred)
{
    for (unsigned attempt = 0; attempt < 2; ++attempt) {
        const xkb_layout_index_t group = attempt == 0 ? preferred : 1 - preferred;
        // Prefer unshifted/main keys over shifted or keypad equivalents.
        for (xkb_level_index_t level = 0; level < 4; ++level) {
            for (xkb_keycode_t code = xkb_keymap_min_keycode(map); code <= xkb_keymap_max_keycode(map); ++code) {
                const xkb_keysym_t *symbols;
                int count = xkb_keymap_key_get_syms_by_level(map, code, group, level, &symbols);
                if (count != 1 || symbols[0] != symbol)
                    continue;
                xkb_mod_mask_t masks[8];
                size_t size = xkb_keymap_key_get_mods_for_level(map, code, group, level, masks, 8);
                if (size)
                    return (Key){code, masks[0], group};
            }
        }
    }
    return (Key){XKB_KEYCODE_INVALID, 0, 0};
}

int main(int argc, char **argv)
{
    if (argc != 5)
        return 2;

    struct xkb_context *context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_rule_names rules = {.rules = "evdev", .model = "pc105", .layout = "us,si"};
    struct xkb_keymap *map = context ? xkb_keymap_new_from_names(context, &rules, XKB_KEYMAP_COMPILE_NO_FLAGS) : NULL;
    if (!map)
        return 1;

    const xkb_keysym_t symbol = strcmp(argv[2], "name") == 0
        ? xkb_keysym_from_name(argv[3], XKB_KEYSYM_NO_FLAGS)
        : xkb_utf32_to_keysym(strtoul(argv[3], NULL, 10));
    Key key = find_key(map, symbol, strcmp(argv[1], "si") == 0);
    if (key.code == XKB_KEYCODE_INVALID) {
        fprintf(stderr, "No physical key for %s\n", argv[3]);
        return 1;
    }

    if (strchr(argv[4], 'c'))
        key.mods |= modifier(map, XKB_MOD_NAME_CTRL);
    if (strchr(argv[4], 'a'))
        key.mods |= modifier(map, XKB_MOD_NAME_ALT);
    if (strchr(argv[4], 's'))
        key.mods |= modifier(map, XKB_MOD_NAME_SHIFT);

    char *keymap = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1);
    if (!keymap)
        return 1;
    const size_t size = strlen(keymap) + 1;
    int fd = memfd_create("marble-keymap", MFD_CLOEXEC);
    if (fd < 0 || write(fd, keymap, size) != (ssize_t)size)
        return 1;

    struct wl_display *display = wl_display_connect(NULL);
    if (!display)
        return 1;
    struct wl_registry *registry = wl_display_get_registry(display);
    const struct wl_registry_listener listener = {.global = global, .global_remove = global_remove};
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(display) < 0 || !seat || !manager)
        return 1;

    struct zwp_virtual_keyboard_v1 *keyboard =
        zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(manager, seat);
    zwp_virtual_keyboard_v1_keymap(keyboard, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, size);
    zwp_virtual_keyboard_v1_modifiers(keyboard, key.mods, 0, 0, key.group);

    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    uint32_t time = now.tv_sec * 1000 + now.tv_nsec / 1000000;
    zwp_virtual_keyboard_v1_key(keyboard, time, key.code - 8, WL_KEYBOARD_KEY_STATE_PRESSED);
    zwp_virtual_keyboard_v1_key(keyboard, time + 1, key.code - 8, WL_KEYBOARD_KEY_STATE_RELEASED);
    zwp_virtual_keyboard_v1_modifiers(keyboard, 0, 0, 0, 0);
    zwp_virtual_keyboard_v1_destroy(keyboard);
    int status = wl_display_roundtrip(display);
    wl_display_disconnect(display);
    close(fd);
    free(keymap);
    xkb_keymap_unref(map);
    xkb_context_unref(context);
    return status < 0;
}
