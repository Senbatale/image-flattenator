package program

import "core:strconv"
import "core:strings"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:math"

import stbi "vendor:stb/image"


main :: proc() {
    arg_path: string
    arg_brightness: string

    arg_len := len(os.args)
    if arg_len < 2 {
        fmt.println("No args. Arg 1 must be path to image file. Arg 2 may be image brightness.")
        return
    } else if arg_len > 3 {
        fmt.println("Too many args. Arg 1 must be path to image file. Arg 2 may be image brightness.")
        return
    } else {
        arg_path = os.args[1]
        if arg_len == 3 do arg_brightness = os.args[2]
    }


    brightness: f32 = 0.55

    if arg_brightness != "" {
        value, ok := strconv.parse_f32(arg_brightness)
        if ok do brightness = value 
    }

    w, h: i32
    channels: i32
    img_data := stbi.load(strings.clone_to_cstring(arg_path, context.temp_allocator), &w, &h, &channels, 0)
    
    if img_data == nil {
        fmt.println("Arg 1 invalid. Arg 1 must be path to image file. Arg 2 may be image brightness.")
        return
    } else {
        fmt.println("Converting...")
    }
    
    defer stbi.image_free(img_data)

    for y: i32 = 0; y < h; y += 1 {
        for x: i32 = 0; x < w; x += 1 {
            fallback_a: u8 = 255

            idx: u64 = (u64(x) + u64(y) * u64(w)) * u64(channels)

            r := &img_data[idx]
            g := &img_data[idx + 1]
            b := &img_data[idx + 2]
            a: ^u8 = &fallback_a

            if channels > 3 do a = &img_data[idx + 3]

            L,  A,  B := color_srgb_to_oklab(r^, g^, b^)
            r^, g^, b^ = color_oklab_to_srgb(brightness, A, B)
        }
    }    
    
    if stbi.write_png(
        strings.clone_to_cstring(
            strings.concatenate({
                filepath.short_stem(arg_path), "_flat.png"}, 
                context.temp_allocator
            ), 
            context.temp_allocator
        ),
        w, h, channels, img_data, w * channels
    ) == 0 {
        fmt.println("Error writing file. I can't help you here; the program processed the image; it just wasn't able to save it.")
    } else {
        fmt.println("Success!")
    }
}


// Oklab credit: Björn Ottosson: https://bottosson.github.io/
// This was also handy: https://gist.github.com/earthbound19/e7fe15fdf8ca3ef814750a61bc75b5ce
srgb_to_linear :: proc(v: u8) -> f32 {
	v := f32(v) / 255
	if v >= 0.04045 {
		return math.pow((v + 0.055) / 1.055, 2.4)
	} else {
		return v / 12.92
	}
}
linear_to_srgb :: proc(v: f32) -> u8 {
	if v >= 0.0031308 {
		return u8(math.round(clamp(
			(1.055 * math.pow(v, 1 / 2.4) - 0.055) * 255, 
			0, 255
		)))
	} else {
		return u8(math.round(clamp(
			(12.92 * v) * 255, 
			0, 255
		)))
	}
}

color_srgb_to_oklab :: proc(r, g, b: u8) -> (f32, f32, f32) {
	r := srgb_to_linear(r)
	g := srgb_to_linear(g)
	b := srgb_to_linear(b)

	l := math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
	m := math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
	s := math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)

	return l * 0.2104542553 + m *  0.7936177850 + s * -0.0040720468,
		   l * 1.9779984951 + m * -2.4285922050 + s *  0.4505937099,
		   l * 0.0259040371 + m *  0.7827717662 + s * -0.8086757660
}

color_oklab_to_srgb :: proc(L, A, B: f32) -> (u8, u8, u8) {
	l := L + A *  0.3963377774 + B *  0.2158037573
	m := L + A * -0.1055613458 + B * -0.0638541728
	s := L + A * -0.0894841775 + B * -1.2914855480

	l = l*l*l
	m = m*m*m
	s = s*s*s

	return linear_to_srgb(l *  4.0767416621 + m * -3.3077115913 + s *  0.2309699292),
		   linear_to_srgb(l * -1.2684380046 + m *  2.6097574011 + s * -0.3413193965),
		   linear_to_srgb(l * -0.0041960863 + m * -0.7034186147 + s *  1.7076147010)
}