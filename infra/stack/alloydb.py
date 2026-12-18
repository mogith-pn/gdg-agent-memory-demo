"""AlloyDB (Postgres + pgvector). Uses the 30-day FREE TRIAL cluster by default.

Free trial facts (docs.cloud.google.com/alloydb/docs/free-trial-cluster):
- one trial cluster per project, ever: destroying it means no second free trial here
- 8 vCPU single-zone primary, storage up to 1 TB, no backups, no HA
- regions include us-central1, asia-south2, asia-southeast1, europe-west1
Hindsight's own migrations run CREATE EXTENSION vector / pg_trgm on first start.
"""

from dataclasses import dataclass

import pulumi
import pulumi_gcp as gcp
import pulumi_random as random

from .network import Network


@dataclass
class Database:
    cluster: gcp.alloydb.Cluster
    instance: gcp.alloydb.Instance
    url: pulumi.Output[str]


def create(region: str, net: Network, trial: bool, public_ip: bool = False) -> Database:
    # No special characters, so the password is safe inside a postgres:// URL.
    password = random.RandomPassword("alloydb-password", length=32, special=False)

    cluster = gcp.alloydb.Cluster(
        "memory-cluster",
        cluster_id="gdg-memory",
        location=region,
        subscription_type="TRIAL" if trial else "STANDARD",
        network_config=gcp.alloydb.ClusterNetworkConfigArgs(network=net.vpc.id),
        initial_user=gcp.alloydb.ClusterInitialUserArgs(user="postgres", password=password.result),
        deletion_policy="FORCE",
        deletion_protection=False,
        opts=pulumi.ResourceOptions(depends_on=[net.psa]),
    )

    instance = gcp.alloydb.Instance(
        "memory-primary",
        cluster=cluster.name,
        instance_id="gdg-memory-primary",
        instance_type="PRIMARY",
        availability_type="ZONAL",
        # Trial clusters provision 8 vCPU; paid clusters can start at 2.
        machine_config=gcp.alloydb.InstanceMachineConfigArgs(cpu_count=8 if trial else 2),
        # Public IP is ONLY for laptop debugging via the AlloyDB Auth Proxy (IAM + mTLS).
        # No authorized networks are added, so raw psql to the public IP is refused.
        network_config=gcp.alloydb.InstanceNetworkConfigArgs(enable_public_ip=True) if public_ip else None,
    )

    url = pulumi.Output.secret(
        pulumi.Output.format(
            "postgresql://postgres:{0}@{1}:5432/postgres", password.result, instance.ip_address
        )
    )
    return Database(cluster=cluster, instance=instance, url=url)
