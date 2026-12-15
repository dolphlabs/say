import "push";
import "../service" as service;

fn test_push_adapter_channel_dispatch_errors() {
    let no_apns: opt[push.ApnsClient] = none;
    let no_fcm: opt[push.FcmClient] = none;
    let no_wp: opt[push.WebPushClient] = none;
    let sender = as_push_sender(new_push_adapter(no_apns, no_fcm, no_wp));
    let send_fn = sender.send;

    let r = send_fn(sender.context, service.PushNotice {
        channel: "apns", target: "tok", title: "Market closed", body: "Resolved YES", link_url: "/m/1",
    });
    if let _ok = r {
        panic("unconfigured apns should fail");
    }
}
