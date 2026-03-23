package example

import (
	"testing"

	"github.com/gruntwork-io/terratest/modules/terraform"
	"github.com/stretchr/testify/assert"
)

func TestLambdaIntegrationResponseName(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "./lambda-integration-response",
	})

	defer terraform.Destroy(t, terraformOptions)
	terraform.InitAndApply(t, terraformOptions)

	roleArn := terraform.Output(t, terraformOptions, "experiment_template_role_arn")
	assert.Contains(t, roleArn, "fis-integration-response")
}
