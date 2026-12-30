resource "aws_key_pair" "eks" {
  key_name   = "eks"
  public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF5rs/5T4EZuf6ZcRHeM6VrA2vNlqObTHX7UgyMir8br enuga@Niranjan"

}


module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.31.0"

  #name               = local.common_name
  name               = "${var.project}"
  kubernetes_version = "1.37"
  create_node_security_group = false
  create_security_group = false
  node_security_group_id = data.aws_ssm_parameter.eks_node_group_sg_id.value
  security_group_id = data.aws_ssm_parameter.eks_control_plane_sg_id.value
  # No customer KMS key
  create_kms_key = false
  encryption_config = null

  # Bastion role is the cluster admin.
  # Don't set enable_cluster_creator_admin_permissions, it duplicates this entry when we apply from bastion
  access_entries = {
    bastion = {
      principal_arn = data.aws_iam_role.bastion.arn
      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }
  # Mandatory
 # most_recent = false gives the default addon version of the control plane version
  addons = {
    vpc-cni = {
      before_compute = true # nodes need networking to become Ready
      most_recent = false
    }
    eks-pod-identity-agent = {
      before_compute = true
      most_recent = false
    }
    kube-proxy = {
      most_recent = false
    }
    coredns = {
      most_recent = false
    }
  }

  # Optional
  

  #By default admin access will be granted for who created it
  enable_cluster_creator_admin_permissions = true

  vpc_id                   = local.vpc_id
  subnet_ids               = local.private_subnet_ids
  control_plane_subnet_ids = local.private_subnet_ids

  


  # EKS Managed Node Group(s)
  eks_managed_node_groups = {
    blue = {
      create = var.enable_blue
      name = "${var.project}-blue" # roboshop-dev-blue
      use_name_prefix = false # exact name, no random suffix
      kubernetes_version = var.blue_version
      # default is true, it replaces nodes on any apply after AWS releases a new AMI
      use_latest_ami_release_version = false
      instance_types = ["c7i-flex.large", "t3.small"]
      capacity_type = "SPOT"
      key_name = aws_key_pair.eks.key_name

      iam_role_additional_policies = {
        EBS = "arn:aws:iam::aws:policy/AmazonEBSCSIDriverPolicyV2"
        EFS = "arn:aws:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
      }
      min_size     = 2
      max_size     = 5
      desired_size = 2

      # This is required AWS LoadBalancerController
      metadata_options = {
        http_endpoint = "enabled"
        http_put_response_hop_limit = 2
        http_tokens = "required"
      }

      labels = {
        nodegroup = "blue"
      }
    }
  }

  tags = {
    Environment = "dev"
    Terraform   = "true"
  }
}