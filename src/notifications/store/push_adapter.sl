import "push";
import "../service" as service;

pub gc struct PushAdapter {
    apns: opt[push.ApnsClient],
    fcm: opt[push.FcmClient],
    webpush: opt[push.WebPushClient],
}

pub fn new_push_adapter(
    apns: opt[push.ApnsClient],
    fcm: opt[push.FcmClient],
    webpush: opt[push.WebPushClient],
) -> PushAdapter {
    return PushAdapter { apns: apns, fcm: fcm, webpush: webpush };
}

fn dispatch_push(a: PushAdapter, msg: service.PushNotice) -> result[bool, str] {
    if msg.channel == "apns" {
        guard let c = a.apns else { return err("push: apns not configured"); }
        guard let _r = push.send_apns(c, push.ApnsMessage {
            device_token: msg.target,
            title: msg.title,
            subtitle: "",
            body: msg.body,
            badge: -1,
            sound: "default",
            push_type: "alert",
            priority: 10,
            expiration: 0,
            collapse_id: "",
            data: {"url": msg.link_url},
        }) else |e| { return err(e.message); }
        return ok(true);
    }
    if msg.channel == "fcm" {
        guard let c = a.fcm else { return err("push: fcm not configured"); }
        guard let _r = push.send_fcm(c, push.FcmMessage {
            token: msg.target,
            topic: "",
            condition: "",
            title: msg.title,
            body: msg.body,
            image: "",
            data: {"url": msg.link_url},
            validate_only: false,
        }) else |e| { return err(e.message); }
        return ok(true);
    }
    if msg.channel == "webpush" {
        guard let c = a.webpush else { return err("push: webpush not configured"); }
        guard let _r = push.send_webpush(c, push.WebPushSubscription {
            endpoint: msg.target,
            p256dh: "",
            auth: "",
        }, b"", push.default_webpush_options()) else |e| { return err(e.message); }
        return ok(true);
    }
    return err("push: unknown channel '" + msg.channel + "'");
}

pub fn as_push_sender(a: PushAdapter) -> service.PushSender[PushAdapter] {
    return service.PushSender[PushAdapter] {
        context: a,
        send: dispatch_push,
    };
}
