import "queue";

fn test_app_queue_backoff_and_cron() {
    assert(retry_delay_sec(1) == 15, "first retry 15s");
    assert(retry_delay_sec(2) == 30, "second retry 30s");
    assert(retry_delay_sec(20) == 3600, "capped at 1h");

    guard let nxt = next_schedule_unix("*/5 * * * *", 1797325200) else |e| { panic(e); }
    assert(nxt == 1797325500, "next 5-min cron tick");

    let q = queue.new_memory_queue();
    guard let jid = queue.enqueue(q, "notifications.fanout", b"{\"market\":\"m1\"}") else |e| { panic(e); }
    assert(len(jid) > 0, "enqueued job id");
    queue.close_queue(q);
}
