"""Identity the Hindsight container runs as: can call Vertex AI and read the DB secret."""

import pulumi_gcp as gcp


def runtime_service_account(project: str, db_secret: gcp.secretmanager.Secret) -> gcp.serviceaccount.Account:
    sa = gcp.serviceaccount.Account(
        "hindsight-run-sa",
        account_id="hindsight-run",
        display_name="Hindsight on Cloud Run",
    )
    gcp.projects.IAMMember(
        "hindsight-run-vertex",
        project=project,
        role="roles/aiplatform.user",
        member=sa.email.apply(lambda e: f"serviceAccount:{e}"),
    )
    access = gcp.secretmanager.SecretIamMember(
        "hindsight-run-secret",
        secret_id=db_secret.id,
        role="roles/secretmanager.secretAccessor",
        member=sa.email.apply(lambda e: f"serviceAccount:{e}"),
    )
    return sa, access
