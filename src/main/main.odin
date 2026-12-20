package client

import "core:c"
import "core:math/rand"

import "../animations"
import "../audio"
import "../terrain"
import "../ui"
import "../utils"

import rl "vendor:raylib"

init :: proc() {
	rl.SetTraceLogLevel(.WARNING)
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})

	if !utils.global.options.on_mobile {
		rl.SetConfigFlags({.MSAA_4X_HINT})
	}

	when ODIN_PLATFORM_SUBTARGET == .Android {
		rl.InitWindow(0, 0, "BS-Odin")
	} else {
		rl.InitWindow(1280, 720, "BS-Odin")
	}
	rl.InitAudioDevice()

	when ODIN_OS != .JS {
		icon := rl.LoadImage("res/images/misc/icon.png")
		rl.SetWindowIcon(icon)
		rl.UnloadImage(icon)
	}

	when ODIN_OS == .JS {
		rl.SetAudioStreamBufferSizeDefault(128)
	}

	audio.init()
	utils.init()
	ui.init()
	animations.init()

	terrain.setSeed(rand.int31())

	changeState(&main_menu_state)
	if client_state != nil && client_state.on_enter != nil {
		client_state.on_enter()
	}
}

update :: proc() {
	utils.startTimer()
	defer utils.stopTimer()

	ui.tick()

	if client_state != nil && client_state.on_update != nil {
		client_state.on_update(f32(utils.dt))
	}

	render()

	free_all(context.temp_allocator)
}

close :: proc() {
	if client_state != nil && client_state.on_exit != nil {
		client_state.on_exit()
	}

	animations.close()
	ui.close()
	utils.close()
	audio.close()

	rl.CloseAudioDevice()
	rl.CloseWindow()
}

shouldRun :: proc() -> bool {
	if utils.global.quit {
		return false
	}
	when ODIN_OS != .JS {
		if rl.WindowShouldClose() {
			return false
		}
	}
	return true
}

windowSizeChanged :: proc(w, h: int) {
	rl.SetWindowSize(c.int(w), c.int(h))
}
