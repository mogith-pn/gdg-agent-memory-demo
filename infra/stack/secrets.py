"""Keep the database URL (contains the password) in Secret Manager, not in env files."""

import pulumi
import pulumi_gcp as gcp


def db_url_secret(url: pulumi.Output[str], depends_on: list) -> gcp.secretmanager.Secret:
    secret = gcp.secretmanager.Secret(
        "hindsight-db-url",
        secret_id="hindsight-db-url",
        replication=gcp.secretmanager.SecretReplicationArgs(
            auto=gcp.secretmanager.SecretReplicationAutoArgs()
        ),
        deletion_protection=False,
        opts=pulumi.ResourceOptions(depends_on=depends_on),
    )
    version = gcp.secretmanager.SecretVersion("hindsight-db-url-v", secret=secret.id, secret_data=url)
    return secret, version
