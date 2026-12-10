# – IAM –

resource "aws_iam_role" "sg_endpoint_role" {
  count              = var.sg_role_arn == null ? 1 : 0
  assume_role_policy = data.aws_iam_policy_document.sg_trust[0].json
  name_prefix        = var.name_prefix
}

resource "aws_iam_role_policy_attachment" "sg_policy_attachment" {
  count      = var.sg_role_arn == null && var.attach_sagemaker_full_access_policy ? 1 : 0
  role       = aws_iam_role.sg_endpoint_role[0].name
  policy_arn = data.aws_iam_policy.sg_full_access.arn
}

resource "aws_iam_role_policy" "sg_endpoint_inline" {
  count  = var.sg_role_arn == null && length(var.execution_role_policy_statements) > 0 ? 1 : 0
  name   = "${var.name_prefix}-inline"
  role   = aws_iam_role.sg_endpoint_role[0].id
  policy = data.aws_iam_policy_document.sg_endpoint_inline[0].json
}
