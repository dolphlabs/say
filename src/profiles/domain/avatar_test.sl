import "builder";
import "image";
import "strings";

fn test_sanitize_avatar_png_thumbnail_and_jpeg_exif() {
    let src = image.new_image(512, 256);
    image.set_rgba(src, 0, 0, 20, 120, 255, 255);
    guard let png = image.encode_png(src) else |e| { panic(e); }

    let pol = default_avatar_policy();
    guard let clean = sanitize_avatar(png, pol) else |e| { panic(e); }
    assert(clean.content_type == "image/png", "png content type");
    assert(clean.width == 256 && clean.height == 128, "aspect-preserving thumbnail");

    let jb = builder.new_bytes();
    let _1 = jb.write(b"\xff\xd8");
    let _2 = jb.write(b"\xff\xe1\x00\x0eExif\x00\x00GPSLOC");
    let _3 = jb.write(b"\xff\xc0\x00\x0b\x08\x00\x20\x00\x20\x01\x01\x11\x00");
    let _4 = jb.write(b"\xff\xda\x00\x02\xff\xd9");
    guard let clean_jpg = sanitize_avatar(jb.finish(), pol) else |e| { panic(e); }
    assert(clean_jpg.content_type == "image/jpeg" && clean_jpg.width == 32, "jpeg probed");
    assert(!strings.contains(to_str(clean_jpg.data), "GPSLOC"), "exif stripped");

    if let _bad = sanitize_avatar(b"not an image", pol) {
        panic("invalid bytes should fail");
    }
}
