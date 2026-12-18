"""Turn on the Google Cloud APIs the stack needs."""

import pulumi_gcp as gcp

SERVICES = [
    "compute.googleapis.com",
    "servicenetworking.googleapis.com",
    "alloydb.googleapis.com",
    "run.googleapis.com",
    "aiplatform.googleapis.com",
    "secretmanager.googleapis.com",
    "artifactregistry.googleapis.com",
]


def enable(project: str) -> list[gcp.projects.Service]:
    # disable_on_destroy=False: `pulumi destroy` leaves APIs on (turning them off
    # is slow, breaks re-deploys, and costs nothing to keep).
    return [
        gcp.projects.Service(
            f"api-{svc.split('.')[0]}",
            project=project,
            service=svc,
            disable_on_destroy=False,
        )
        for svc in SERVICES
    ]
