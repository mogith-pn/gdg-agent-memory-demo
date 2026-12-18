"""Agent memory demo stack.

Order: APIs -> network -> AlloyDB -> DB URL secret -> service account -> Cloud Run.
The Artifact Registry repo, Pulumi state bucket and CI identity are created once by
scripts/bootstrap.sh (they must exist before this program can run in CI).
"""

import os

import pulumi
import pulumi_gcp as gcp

from stack import alloydb, apis, cloudrun, iam, network, secrets

cfg = pulumi.Config()
gcp_cfg = pulumi.Config("gcp")
project = gcp_cfg.require("project")
region = gcp_cfg.require("region")

# Env vars win over config so CI/Makefile can toggle without editing Pulumi.dev.yaml.
deploy_app = (os.environ.get("DEPLOY_APP") or str(cfg.get_bool("deployApp", True))).lower() == "true"
min_instances = int(os.environ.get("MIN_INSTANCES") or cfg.get_int("minInstances", 0))
image_tag = os.environ.get("IMAGE_TAG") or "latest"

enabled = apis.enable(project)
net = network.create(region, depends_on=enabled)
db = alloydb.create(region, net, trial=cfg.get_bool("alloydbTrial", True))

pulumi.export("alloydb_cluster", db.cluster.name)
pulumi.export("alloydb_ip", db.instance.ip_address)
db_secret, db_secret_version = secrets.db_url_secret(db.url, depends_on=enabled)
runtime_sa, secret_access = iam.runtime_service_account(project, db_secret)
if deploy_app:
    image = f"{region}-docker.pkg.dev/{project}/gdg-demo/hindsight:{image_tag}"
    svc = cloudrun.hindsight_service(
        project=project,
        region=region,
        image=image,
        min_instances=min_instances,
        net=net,
        runtime_sa=runtime_sa,
        db_secret=db_secret,
        deployer_sa=cfg.get("deployerSa") or "",
        depends_on=[db_secret_version, secret_access]
    )
    pulumi.export("url", svc.uri)
    pulumi.export("image", image)
    pulumi.export("proxy_command", f"gcloud run services proxy hindsight --region {region} --port 8080")
else:
    pulumi.export("url", "")
    pulumi.log.info("deployApp=false: Cloud Run removed, AlloyDB kept.")

pulumi.export("project_number", gcp.organizations.get_project(project_id=project).number)
