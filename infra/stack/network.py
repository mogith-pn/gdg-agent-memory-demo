"""Private network: Cloud Run reaches AlloyDB over private IP (no public DB)."""

from dataclasses import dataclass

import pulumi
import pulumi_gcp as gcp


@dataclass
class Network:
    vpc: gcp.compute.Network
    subnet: gcp.compute.Subnetwork
    psa: gcp.servicenetworking.Connection


def create(region: str, depends_on: list) -> Network:
    opts = pulumi.ResourceOptions(depends_on=depends_on)

    vpc = gcp.compute.Network("demo-vpc", auto_create_subnetworks=False, opts=opts)

    # Subnet used by Cloud Run "Direct VPC egress" (free, no VPC connector VMs).
    subnet = gcp.compute.Subnetwork(
        "demo-subnet",
        network=vpc.id,
        region=region,
        ip_cidr_range="10.10.0.0/24",
        private_ip_google_access=True,
    )

    # Private services access: an IP range Google uses for AlloyDB inside our VPC.
    psa_range = gcp.compute.GlobalAddress(
        "alloydb-psa-range",
        purpose="VPC_PEERING",
        address_type="INTERNAL",
        prefix_length=16,
        network=vpc.id,
    )
    psa = gcp.servicenetworking.Connection(
        "alloydb-psa",
        network=vpc.id,
        service="servicenetworking.googleapis.com",
        reserved_peering_ranges=[psa_range.name],
        # ABANDON avoids the well-known "cannot delete peering while producer
        # services exist" failure on destroy; the peering goes away with the VPC.
        deletion_policy="ABANDON",
    )
    return Network(vpc=vpc, subnet=subnet, psa=psa)
