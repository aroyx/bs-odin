package main

import "base:runtime"
import "core:c"
import rl "vendor:raylib"

import client ".."

@(export, link_name = "odin_main")
android_entry :: proc "c" (argc: c.int, argv: [^]cstring) -> c.int {
	context = runtime.default_context()

	client.init()
	for !rl.WindowShouldClose() && client.shouldRun() {
		client.update()
	}
	client.close()
	return 0
}
