import "secrets";
import "strings";
import "zokor";

pub gc struct SecretProviderSettings {
    provider: str,
    vault_addr: str,
    vault_token: str,
    vault_mount: str,
    vault_namespace: str,
    aws_region: str,
    aws_access_key: str,
    aws_secret_key: str,
    aws_endpoint: str,
    gcp_sa_json: str,
    cache_ttl_sec: int,
}

pub fn secret_provider_from(cfg: zokor.Config) -> SecretProviderSettings {
    let prov = strings.to_lower(strings.trim(zokor.str_or(cfg, "SECRETS_PROVIDER", "env")));
    return SecretProviderSettings {
        provider: prov,
        vault_addr: zokor.str_or(cfg, "VAULT_ADDR", ""),
        vault_token: zokor.str_or(cfg, "VAULT_TOKEN", ""),
        vault_mount: zokor.str_or(cfg, "VAULT_MOUNT", "secret"),
        vault_namespace: zokor.str_or(cfg, "VAULT_NAMESPACE", ""),
        aws_region: zokor.str_or(cfg, "AWS_REGION", "us-east-1"),
        aws_access_key: zokor.str_or(cfg, "AWS_ACCESS_KEY_ID", ""),
        aws_secret_key: zokor.str_or(cfg, "AWS_SECRET_ACCESS_KEY", ""),
        aws_endpoint: zokor.str_or(cfg, "AWS_SECRETS_ENDPOINT", ""),
        gcp_sa_json: zokor.str_or(cfg, "GCP_SERVICE_ACCOUNT_JSON", ""),
        cache_ttl_sec: zokor.int_or(cfg, "SECRETS_CACHE_TTL_SEC", secrets.DEFAULT_CACHE_TTL_SEC),
    };
}

pub fn open_secrets_client(s: SecretProviderSettings) -> result[opt[secrets.Client], str] {
    if len(s.provider) == 0 || s.provider == "env" {
        return ok(none);
    }
    if s.provider == "vault" {
        if len(s.vault_addr) == 0 || len(s.vault_token) == 0 {
            return err("secrets: VAULT_ADDR and VAULT_TOKEN are required");
        }
        return ok(some(secrets.new_vault(secrets.VaultConfig {
            addr: s.vault_addr,
            token: s.vault_token,
            mount: s.vault_mount,
            namespace: s.vault_namespace,
            kv_v1: false,
            cache_ttl_sec: s.cache_ttl_sec,
            timeout_ns: 0,
            ca_path: "",
        })));
    }
    if s.provider == "aws" {
        let ac = secrets.default_aws_config(s.aws_region, s.aws_access_key, s.aws_secret_key);
        ac.endpoint = s.aws_endpoint;
        ac.cache_ttl_sec = s.cache_ttl_sec;
        return ok(some(secrets.new_aws(ac)));
    }
    if s.provider == "gcp" {
        guard let gcp_cfg = secrets.gcp_config_from_json(s.gcp_sa_json) else |e| {
            return err(e);
        }
        gcp_cfg.cache_ttl_sec = s.cache_ttl_sec;
        return ok(some(secrets.new_gcp(gcp_cfg)));
    }
    return err("secrets: unknown SECRETS_PROVIDER '" + s.provider + "'");
}

pub fn resolve_secret(sm: opt[secrets.Client], name: str, fallback: str) -> str {
    if let client = sm {
        if let val = secrets.get_string(client, name) {
            if len(val) > 0 {
                return val;
            }
        }
    }
    return fallback;
}
