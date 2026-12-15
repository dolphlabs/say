import "image";

pub gc struct AvatarPolicy {
    max_bytes: int,
    max_input_dim: int,
    thumb_dim: int,
}

pub gc struct SanitizedAvatar {
    content_type: str,
    width: int,
    height: int,
    data: bytes,
}

pub fn default_avatar_policy() -> AvatarPolicy {
    return AvatarPolicy {
        max_bytes: 5242880,
        max_input_dim: 4096,
        thumb_dim: 256,
    };
}

pub fn sanitize_avatar(raw: bytes, policy: AvatarPolicy) -> result[SanitizedAvatar, str] {
    if len(raw) == 0 {
        return err("AVATAR_EMPTY");
    }
    if len(raw) > policy.max_bytes {
        return err("AVATAR_TOO_LARGE");
    }
    guard let info = image.probe(raw) else |e| {
        return err("AVATAR_INVALID_FORMAT:" + e);
    }
    if info.width <= 0 || info.height <= 0 ||
       info.width > policy.max_input_dim || info.height > policy.max_input_dim {
        return err("AVATAR_DIMENSIONS_OUT_OF_RANGE");
    }

    if info.format == image.Format.Png {
        guard let decoded = image.decode_png(raw) else |e| {
            return err("AVATAR_DECODE_FAILED:" + e);
        }
        let thumb = image.thumbnail(decoded, policy.thumb_dim, policy.thumb_dim);
        guard let out = image.encode_png(thumb) else |e| {
            return err("AVATAR_ENCODE_FAILED:" + e);
        }
        return ok(SanitizedAvatar {
            content_type: "image/png",
            width: thumb.width,
            height: thumb.height,
            data: out,
        });
    }

    if info.format == image.Format.Jpeg {
        guard let clean = image.strip_metadata(raw) else |e| {
            return err("AVATAR_STRIP_FAILED:" + e);
        }
        return ok(SanitizedAvatar {
            content_type: "image/jpeg",
            width: info.width,
            height: info.height,
            data: clean,
        });
    }

    if info.format == image.Format.WebP {
        return ok(SanitizedAvatar {
            content_type: "image/webp",
            width: info.width,
            height: info.height,
            data: raw,
        });
    }

    return err("AVATAR_UNSUPPORTED_FORMAT");
}
