import "queue";
import "../config" as config;

pub fn new_app_queue(s: config.Settings) -> queue.Queue {
    if len(s.redis_url) > 0 {
        return queue.new_redis_queue(s.redis_url, s.service_name);
    }
    if len(s.database_url) > 0 {
        return queue.new_pg_queue(s.database_url, "say_background_jobs");
    }
    return queue.new_memory_queue();
}

pub fn retry_delay_sec(attempt: int) -> int {
    return queue.backoff_delay_sec(attempt, 15, 3600);
}

pub fn next_schedule_unix(cron_expr: str, after_unix: int) -> result[int, str] {
    guard let sched = queue.parse_cron(cron_expr) else |e| {
        return err(e);
    }
    return ok(queue.next_cron_unix(sched, after_unix));
}
