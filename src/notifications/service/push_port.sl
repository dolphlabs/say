pub gc struct PushNotice {
    channel: str,
    target: str,
    title: str,
    body: str,
    link_url: str,
}

pub gc struct PushSender[P] {
    context: P,
    send: fn(P, PushNotice) -> result[bool, str],
}
