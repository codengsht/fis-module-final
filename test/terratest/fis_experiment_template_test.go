package test

import (
	"encoding/json"
	"fmt"
	"testing"
	"time"

	"github.com/gruntwork-io/terratest/modules/random"
	"github.com/gruntwork-io/terratest/modules/terraform"
	tfjson "github.com/hashicorp/terraform-json"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

// ---------------------------------------------------------------------------
// Top-level test function
// ---------------------------------------------------------------------------

func TestFisExperimentTemplate(t *testing.T) {
	// Apply shared fixtures (KMS key) once for the entire suite.
	sharedFixturesDir := "../examples/shared-fixtures"
	sharedOpts := &terraform.Options{
		TerraformDir: sharedFixturesDir,
		NoColor:      true,
	}

	// Use t.Cleanup instead of defer so the shared fixture is destroyed
	// AFTER all parallel subtests complete, not when this function returns.
	t.Cleanup(func() { terraform.Destroy(t, sharedOpts) })
	terraform.InitAndApply(t, sharedOpts)

	kmsKeyArn := terraform.Output(t, sharedOpts, "kms_key_arn")
	require.NotEmpty(t, kmsKeyArn, "shared-fixtures kms_key_arn output must not be empty")

	fisRoleArn := terraform.Output(t, sharedOpts, "fis_role_arn")
	require.NotEmpty(t, fisRoleArn, "shared-fixtures fis_role_arn output must not be empty")

	// --- Baseline single-action subtest ---

	t.Run("S3Action", func(t *testing.T) {
		t.Parallel()
		opts := defaultTerraformOptions(t, "../examples/s3-action", kmsKeyArn, fisRoleArn, random.UniqueId())
		defer terraform.Destroy(t, opts)
		terraform.InitAndApply(t, opts)

		// Feature: fis-terratest, Property 1: Successful template creation
		assertTemplateCreated(t, opts)

		// Feature: fis-terratest, Property 2: Action names output matches configured action names
		actionNames := terraform.OutputList(t, opts, "action_names")
		assert.Contains(t, actionNames, "s3-pause-replication")
		assert.Len(t, actionNames, 1)

		// Feature: fis-terratest, Property 3: Target names output matches configured target names
		targetNames := terraform.OutputList(t, opts, "target_names")
		assert.Contains(t, targetNames, "s3-target")
		assert.Len(t, targetNames, 1)

		// Feature: fis-terratest, Property 4: Stop condition count matches configured count
		stopConditionCount := terraform.Output(t, opts, "stop_condition_count")
		assert.Equal(t, "1", stopConditionCount)
	})

	// --- Multi-action and state validation subtests ---

	t.Run("MultiAction", func(t *testing.T) {
		t.Parallel()
		opts := defaultTerraformOptions(t, "../examples/multi-action", kmsKeyArn, fisRoleArn, random.UniqueId())
		defer terraform.Destroy(t, opts)
		terraform.InitAndApply(t, opts)

		// Feature: fis-terratest, Property 1: Successful template creation
		assertTemplateCreated(t, opts)

		// Feature: fis-terratest, Property 2: Action names output matches configured action names
		actionNames := terraform.OutputList(t, opts, "action_names")
		assert.Len(t, actionNames, 3)
		assert.Contains(t, actionNames, "s3-pause-replication")
		assert.Contains(t, actionNames, "lambda-add-delay")
		assert.Contains(t, actionNames, "dynamodb-pause-replication")

		// Feature: fis-terratest, Property 3: Target names output matches configured target names
		targetNames := terraform.OutputList(t, opts, "target_names")
		assert.Len(t, targetNames, 3)
		assert.Contains(t, targetNames, "s3-target")
		assert.Contains(t, targetNames, "lambda-target")
		assert.Contains(t, targetNames, "dynamodb-target")

		// Feature: fis-terratest, Property 4: Stop condition count matches configured count
		stopConditionCount := terraform.Output(t, opts, "stop_condition_count")
		assert.Equal(t, "2", stopConditionCount)

		// State validation
		attrs := getResourceFromState(t, opts, "module.fis.aws_fis_experiment_template.main")

		// Feature: fis-terratest, Property 5: Persisted action_id matches configured FIS action ID
		actions, ok := attrs["action"].([]interface{})
		require.True(t, ok, "action attribute should be a list")

		s3Action := findBlockByField(actions, "name", "s3-pause-replication")
		require.NotNil(t, s3Action, "s3-pause-replication action not found in state")
		assert.Equal(t, "aws:s3:bucket-pause-replication", s3Action["action_id"])

		lambdaAction := findBlockByField(actions, "name", "lambda-add-delay")
		require.NotNil(t, lambdaAction, "lambda-add-delay action not found in state")
		assert.Equal(t, "aws:lambda:invocation-add-delay", lambdaAction["action_id"])

		dynamodbAction := findBlockByField(actions, "name", "dynamodb-pause-replication")
		require.NotNil(t, dynamodbAction, "dynamodb-pause-replication action not found in state")
		assert.Equal(t, "aws:dynamodb:global-table-pause-replication", dynamodbAction["action_id"])

		// Feature: fis-terratest, Property 6: Persisted target attributes match configured values
		targets, ok := attrs["target"].([]interface{})
		require.True(t, ok, "target attribute should be a list")

		s3Target := findBlockByField(targets, "name", "s3-target")
		require.NotNil(t, s3Target, "s3-target not found in state")
		assert.Equal(t, "aws:s3:bucket", s3Target["resource_type"])
		assert.Equal(t, "ALL", s3Target["selection_mode"])

		lambdaTarget := findBlockByField(targets, "name", "lambda-target")
		require.NotNil(t, lambdaTarget, "lambda-target not found in state")
		assert.Equal(t, "aws:lambda:function", lambdaTarget["resource_type"])
		assert.Equal(t, "ALL", lambdaTarget["selection_mode"])

		dynamodbTarget := findBlockByField(targets, "name", "dynamodb-target")
		require.NotNil(t, dynamodbTarget, "dynamodb-target not found in state")
		assert.Equal(t, "aws:dynamodb:global-table", dynamodbTarget["resource_type"])
		assert.Equal(t, "ALL", dynamodbTarget["selection_mode"])

		// Feature: fis-terratest, Property 8: Persisted log configuration contains valid CloudWatch log group ARN
		logConfig, ok := attrs["log_configuration"].([]interface{})
		require.True(t, ok, "log_configuration should be a list")
		require.Len(t, logConfig, 1)
		logConfigBlock := logConfig[0].(map[string]interface{})
		cwConfig, ok := logConfigBlock["cloudwatch_logs_configuration"].([]interface{})
		require.True(t, ok, "cloudwatch_logs_configuration should be a list")
		require.Len(t, cwConfig, 1)
		cwConfigBlock := cwConfig[0].(map[string]interface{})
		logGroupArn := cwConfigBlock["log_group_arn"].(string)
		require.NotEmpty(t, logGroupArn)

		expectedLogGroupArn := terraform.Output(t, opts, "cloudwatch_log_group_arn") + ":*"
		assert.Equal(t, expectedLogGroupArn, logGroupArn)
	})

	t.Run("ActionChaining", func(t *testing.T) {
		t.Parallel()
		opts := defaultTerraformOptions(t, "../examples/action-chaining", kmsKeyArn, fisRoleArn, random.UniqueId())
		defer terraform.Destroy(t, opts)
		terraform.InitAndApply(t, opts)

		// Feature: fis-terratest, Property 1: Successful template creation
		assertTemplateCreated(t, opts)

		// Feature: fis-terratest, Property 2: Action names output matches configured action names
		actionNames := terraform.OutputList(t, opts, "action_names")
		assert.Len(t, actionNames, 2)
		assert.Contains(t, actionNames, "s3-pause-replication")
		assert.Contains(t, actionNames, "lambda-add-delay")

		// Feature: fis-terratest, Property 3: Target names output matches configured target names
		targetNames := terraform.OutputList(t, opts, "target_names")
		assert.Len(t, targetNames, 2)
		assert.Contains(t, targetNames, "s3-target")
		assert.Contains(t, targetNames, "lambda-target")

		// Feature: fis-terratest, Property 4: Stop condition count matches configured count
		stopConditionCount := terraform.Output(t, opts, "stop_condition_count")
		assert.Equal(t, "1", stopConditionCount)

		// State validation
		attrs := getResourceFromState(t, opts, "module.fis.aws_fis_experiment_template.main")

		// Feature: fis-terratest, Property 5: Persisted action_id matches configured FIS action ID
		actions, ok := attrs["action"].([]interface{})
		require.True(t, ok)

		s3Action := findBlockByField(actions, "name", "s3-pause-replication")
		require.NotNil(t, s3Action)
		assert.Equal(t, "aws:s3:bucket-pause-replication", s3Action["action_id"])

		lambdaAction := findBlockByField(actions, "name", "lambda-add-delay")
		require.NotNil(t, lambdaAction)
		assert.Equal(t, "aws:lambda:invocation-add-delay", lambdaAction["action_id"])

		// Verify start_after is set on the chained action
		startAfter, ok := lambdaAction["start_after"].([]interface{})
		require.True(t, ok, "start_after should be a list")
		assert.Contains(t, startAfter, "s3-pause-replication")

		// Verify actions.targets mappings are persisted in state
		s3ActionTargets, ok := s3Action["target"].([]interface{})
		require.True(t, ok, "s3 action target should be a list")
		s3BucketsMapping := findBlockByField(s3ActionTargets, "key", "Buckets")
		require.NotNil(t, s3BucketsMapping, "Buckets target mapping not found on s3 action")
		assert.Equal(t, "s3-target", s3BucketsMapping["value"])

		lambdaActionTargets, ok := lambdaAction["target"].([]interface{})
		require.True(t, ok, "lambda action target should be a list")
		lambdaFunctionsMapping := findBlockByField(lambdaActionTargets, "key", "Functions")
		require.NotNil(t, lambdaFunctionsMapping, "Functions target mapping not found on lambda action")
		assert.Equal(t, "lambda-target", lambdaFunctionsMapping["value"])
	})

	// --- Nested fields subtest ---

	t.Run("NestedFields", func(t *testing.T) {
		t.Parallel()
		opts := defaultTerraformOptions(t, "../examples/nested-fields", kmsKeyArn, fisRoleArn, random.UniqueId())
		defer terraform.Destroy(t, opts)
		terraform.InitAndApply(t, opts)

		// Feature: fis-terratest, Property 1: Successful template creation
		assertTemplateCreated(t, opts)

		// Feature: fis-terratest, Property 2: Action names output matches configured action names
		actionNames := terraform.OutputList(t, opts, "action_names")
		assert.Contains(t, actionNames, "s3-pause-replication")
		assert.Contains(t, actionNames, "lambda-add-delay")
		assert.Len(t, actionNames, 2)

		// Feature: fis-terratest, Property 3: Target names output matches configured target names
		targetNames := terraform.OutputList(t, opts, "target_names")
		assert.Contains(t, targetNames, "lambda-target-by-arn")
		assert.Contains(t, targetNames, "s3-target-by-filter")
		assert.Len(t, targetNames, 2)

		// Feature: fis-terratest, Property 4: Stop condition count matches configured count
		stopConditionCount := terraform.Output(t, opts, "stop_condition_count")
		assert.Equal(t, "1", stopConditionCount)

		// State validation
		attrs := getResourceFromState(t, opts, "module.fis.aws_fis_experiment_template.main")

		// Feature: fis-terratest, Property 5: Persisted action_id matches configured FIS action ID
		actions, ok := attrs["action"].([]interface{})
		require.True(t, ok)
		s3Action := findBlockByField(actions, "name", "s3-pause-replication")
		require.NotNil(t, s3Action)
		assert.Equal(t, "aws:s3:bucket-pause-replication", s3Action["action_id"])
		lambdaAction := findBlockByField(actions, "name", "lambda-add-delay")
		require.NotNil(t, lambdaAction)
		assert.Equal(t, "aws:lambda:invocation-add-delay", lambdaAction["action_id"])

		// Feature: fis-terratest, Property 6: Persisted target attributes match configured values
		targets, ok := attrs["target"].([]interface{})
		require.True(t, ok)

		// Target by ARN: validates resource_arns
		arnTarget := findBlockByField(targets, "name", "lambda-target-by-arn")
		require.NotNil(t, arnTarget)
		assert.Equal(t, "aws:lambda:function", arnTarget["resource_type"])
		assert.Equal(t, "ALL", arnTarget["selection_mode"])

		// Feature: fis-terratest, Property 7: Persisted nested target fields match configured inputs
		// resource_arns
		resourceArns, ok := arnTarget["resource_arns"].([]interface{})
		require.True(t, ok, "resource_arns should be a list")
		assert.Len(t, resourceArns, 2)
		resourceArnsString := fmt.Sprint(resourceArns)
		assert.Contains(t, resourceArnsString, "arn:aws:lambda:us-east-1:")
		assert.Contains(t, resourceArnsString, ":function:fake-fn-one")
		assert.Contains(t, resourceArnsString, ":function:fake-fn-two")

		// Target by filter: validates filters
		filterTarget := findBlockByField(targets, "name", "s3-target-by-filter")
		require.NotNil(t, filterTarget)
		assert.Equal(t, "aws:s3:bucket", filterTarget["resource_type"])
		assert.Equal(t, "ALL", filterTarget["selection_mode"])

		// filter
		filters, ok := filterTarget["filter"].([]interface{})
		require.True(t, ok, "filter should be a list")
		assert.Len(t, filters, 1)
		bucketNameFilter := findBlockByField(filters, "path", "BucketName")
		require.NotNil(t, bucketNameFilter, "BucketName filter not found")
		filterValues, ok := bucketNameFilter["values"].([]interface{})
		require.True(t, ok)
		assert.Len(t, filterValues, 2)
		assert.Contains(t, filterValues, "fake-bucket-one")
		assert.Contains(t, filterValues, "fake-bucket-two")

		// resource_tag (order-independent)
		resourceTags, ok := filterTarget["resource_tag"].([]interface{})
		require.True(t, ok, "resource_tag should be a list")
		assert.Len(t, resourceTags, 2)
		envTag := findBlockByField(resourceTags, "key", "Environment")
		require.NotNil(t, envTag, "Environment tag not found")
		assert.Equal(t, "test", envTag["value"])
		teamTag := findBlockByField(resourceTags, "key", "Team")
		require.NotNil(t, teamTag, "Team tag not found")
		assert.Equal(t, "platform", teamTag["value"])

		// Feature: fis-terratest, Property 8: Persisted log configuration contains valid CloudWatch log group ARN
		logConfig, ok := attrs["log_configuration"].([]interface{})
		require.True(t, ok)
		require.Len(t, logConfig, 1)
		logConfigBlock := logConfig[0].(map[string]interface{})
		cwConfig, ok := logConfigBlock["cloudwatch_logs_configuration"].([]interface{})
		require.True(t, ok)
		require.Len(t, cwConfig, 1)
		cwConfigBlock := cwConfig[0].(map[string]interface{})
		logGroupArn := cwConfigBlock["log_group_arn"].(string)
		require.NotEmpty(t, logGroupArn)
		expectedLogGroupArn := terraform.Output(t, opts, "cloudwatch_log_group_arn") + ":*"
		assert.Equal(t, expectedLogGroupArn, logGroupArn)
	})

}

// ---------------------------------------------------------------------------
// Helper functions
// ---------------------------------------------------------------------------

// defaultTerraformOptions constructs terraform.Options for a scenario example
// directory, passing the shared KMS key ARN and enabling retryable errors.
func defaultTerraformOptions(t *testing.T, exampleDir string, kmsKeyArn string, roleArn string, uniqueID string) *terraform.Options {
	opts := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: exampleDir,
		Vars: map[string]interface{}{
			"kms_key_arn": kmsKeyArn,
			"role_arn":    roleArn,
			"unique_id":   uniqueID,
		},
		NoColor: true,
	})
	// Add KMS key propagation error as retryable — CloudWatch Logs may reject
	// the key briefly after creation while the key policy propagates.
	opts.RetryableTerraformErrors["The specified KMS Key Id is not in active state"] = "KMS key policy propagation delay"
	// Override retry settings AFTER WithDefaultRetryableErrors (which sets its own defaults of 3 retries / 5s).
	opts.MaxRetries = 10
	opts.TimeBetweenRetries = 30 * time.Second
	return opts
}

// assertTemplateCreated reads the experiment_template_id output and asserts it
// is non-empty, confirming the FIS experiment template was created.
func assertTemplateCreated(t *testing.T, opts *terraform.Options) {
	templateID := terraform.Output(t, opts, "experiment_template_id")
	require.NotEmpty(t, templateID, "experiment_template_id must not be empty")
}

// ---------------------------------------------------------------------------
// State parsing helpers
// ---------------------------------------------------------------------------

// getResourceFromState runs `terraform show -json`, parses the state output,
// locates the resource at the given address (e.g.
// "module.fis.aws_fis_experiment_template.main"), and returns its
// AttributeValues as map[string]interface{}.
//
// It walks both RootModule.Resources and all ChildModules recursively to
// handle module-scoped resources.
func getResourceFromState(t *testing.T, opts *terraform.Options, addr string) map[string]interface{} {
	// terraform.Show returns the JSON output of `terraform show -json`.
	jsonStr := terraform.Show(t, opts)

	// When no plan file is set, `terraform show -json` returns a State object.
	var state tfjson.State
	err := json.Unmarshal([]byte(jsonStr), &state)
	require.NoError(t, err, "failed to parse terraform show -json output")
	require.NotNil(t, state.Values, "terraform state has no values")
	require.NotNil(t, state.Values.RootModule, "terraform state has no root module")

	resource := findResourceInModule(state.Values.RootModule, addr)
	require.NotNil(t, resource, "resource %s not found in terraform state", addr)
	require.NotNil(t, resource.AttributeValues, "resource %s has no attribute values", addr)

	return resource.AttributeValues
}

// findResourceInModule recursively searches a StateModule and its children for
// a resource matching the given address.
func findResourceInModule(module *tfjson.StateModule, addr string) *tfjson.StateResource {
	for _, r := range module.Resources {
		if r.Address == addr {
			return r
		}
	}
	for _, child := range module.ChildModules {
		if found := findResourceInModule(child, addr); found != nil {
			return found
		}
	}
	return nil
}

// ---------------------------------------------------------------------------
// Order-independent nested block helpers
// ---------------------------------------------------------------------------

// findBlockByField searches a slice of maps (representing nested blocks like
// action or target) for one where field == value. Returns nil if not found.
// This enables order-independent matching by name/key rather than array index.
func findBlockByField(blocks []interface{}, field string, value string) map[string]interface{} {
	for _, raw := range blocks {
		block, ok := raw.(map[string]interface{})
		if !ok {
			continue
		}
		if v, exists := block[field]; exists {
			if fmt.Sprintf("%v", v) == value {
				return block
			}
		}
	}
	return nil
}
