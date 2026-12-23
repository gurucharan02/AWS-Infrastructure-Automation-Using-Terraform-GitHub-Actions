aws s3api create-bucket --bucket tf-s3-state-277396470764 --region us-west-2 \
  --create-bucket-configuration LocationConstraint=us-west-2

aws s3api put-bucket-versioning --bucket tf-s3-state-277396470764 \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption --bucket tf-s3-state-277396470764 \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-public-access-block --bucket tf-s3-state-277396470764 \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
