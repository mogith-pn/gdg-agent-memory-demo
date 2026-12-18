"""Hindsight on Cloud Run.

Key settings:
- cpu_idle=False ("CPU always allocated"): Hindsight extracts facts in a background
  worker AFTER the retain request returns. With the default (CPU only during
  requests) that work stalls and memories never become searchable.
- max 1 instance: one stable HINDSIGHT_API_WORKER_ID, and caps cost.
- private: no allUsers invoker. Use `gcloud run services proxy` from your laptop.
"""

import re
from pathlib import Path

import pulumi_gcp as gcp
import pulumi

from .network import Network

ENV_FILE = Path(__file__).resolve().parents[2] / "hindsight-service" / "hindsight.env"
V2 = gcp.cloudrunv2


def _load_env(project: str, region: str) -> dict[str, str]:
    """Read KEY=VALUE lines from hindsight-service/hindsight.env, fill ${GCP_*}."""
    subs = {"GCP_PROJECT": project, "GCP_REGION": region}
    env = {}
    for line in ENV_FILE.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, _, value = line.partition("=")
        env[key.strip()] = re.sub(r"\$\{(\w+)\}", lambda m: subs.get(m.group(1), m.group(0)), value.strip())
    return env


def hindsight_service(
    *,
    project: str,
    region: str,
    image: str,
    min_instances: int,
    net: Network,
    runtime_sa: gcp.serviceaccount.Account,
    db_secret: gcp.secretmanager.Secret,
    deployer_sa: str,
    depends_on: str,
) -> V2.Service:
    envs = [V2.ServiceTemplateContainerEnvArgs(name=k, value=v) for k, v in _load_env(project, region).items()]
    envs.append(
        V2.ServiceTemplateContainerEnvArgs(
            name="HINDSIGHT_API_DATABASE_URL",
            value_source=V2.ServiceTemplateContainerEnvValueSourceArgs(
                secret_key_ref=V2.ServiceTemplateContainerEnvValueSourceSecretKeyRefArgs(
                    secret=db_secret.secret_id, version="latest"
                )
            ),
        )
    )

    svc = V2.Service(
        "hindsight",
        name="hindsight",
        location=region,
        ingress="INGRESS_TRAFFIC_ALL",  # reachable, but every call needs a Google identity token
        deletion_protection=False,
        opts=pulumi.ResourceOptions(depends_on=depends_on),
        template=V2.ServiceTemplateArgs(
            service_account=runtime_sa.email,
            timeout="300s",
            scaling=V2.ServiceTemplateScalingArgs(min_instance_count=min_instances, max_instance_count=1),
            vpc_access=V2.ServiceTemplateVpcAccessArgs(
                network_interfaces=[
                    V2.ServiceTemplateVpcAccessNetworkInterfaceArgs(network=net.vpc.id, subnetwork=net.subnet.id)
                ],
                egress="PRIVATE_RANGES_ONLY",  # DB over VPC; Vertex AI over Google's network
            ),
            containers=[
                V2.ServiceTemplateContainerArgs(
                    image=image,
                    ports=V2.ServiceTemplateContainerPortsArgs(container_port=8888),
                    envs=envs,
                    resources=V2.ServiceTemplateContainerResourcesArgs(
                        limits={"cpu": "1", "memory": "2Gi"},
                        cpu_idle=False,
                        startup_cpu_boost=True,
                    ),
                    # First start runs DB migrations; give it up to ~5 minutes.
                    startup_probe=V2.ServiceTemplateContainerStartupProbeArgs(
                        http_get=V2.ServiceTemplateContainerStartupProbeHttpGetArgs(path="/health"),
                        initial_delay_seconds=10,
                        period_seconds=10,
                        timeout_seconds=5,
                        failure_threshold=30,
                    ),
                )
            ],
        ),
    )

    if deployer_sa:
        V2.ServiceIamMember(
            "hindsight-invoker-ci",
            name=svc.name,
            location=region,
            role="roles/run.invoker",
            member=f"serviceAccount:{deployer_sa}",
        )
    return svc
