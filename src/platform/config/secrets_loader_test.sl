import "secrets";

fn test_resolve_secret_fallback_and_override() {
    let none_client: opt[secrets.Client] = none;
    assert(resolve_secret(none_client, "otp_secret", "env-fallback") == "env-fallback", "env fallback");

    let mem = secrets.new_memory(60);
    let _p = secrets.put(mem, "otp_secret", "vault-override");
    assert(resolve_secret(some(mem), "otp_secret", "env-fallback") == "vault-override", "secret override");
    assert(resolve_secret(some(mem), "missing_key", "env-fallback") == "env-fallback", "missing falls back");
    secrets.close(mem);
}

fn test_open_secrets_client_validation() {
    let env_s = SecretProviderSettings {
        provider: "env", vault_addr: "", vault_token: "", vault_mount: "secret",
        vault_namespace: "", aws_region: "us-east-1", aws_access_key: "",
        aws_secret_key: "", aws_endpoint: "", gcp_sa_json: "", cache_ttl_sec: 60,
    };
    guard let opt_c = open_secrets_client(env_s) else |e| { panic(e); }
    if let _x = opt_c {
        panic("env provider should return none");
    }

    let bad_vault = SecretProviderSettings {
        provider: "vault", vault_addr: "", vault_token: "", vault_mount: "secret",
        vault_namespace: "", aws_region: "", aws_access_key: "",
        aws_secret_key: "", aws_endpoint: "", gcp_sa_json: "", cache_ttl_sec: 60,
    };
    if let _ok = open_secrets_client(bad_vault) {
        panic("vault without addr/token should fail");
    }
}
