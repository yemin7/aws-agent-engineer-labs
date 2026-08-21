# 1. Gather Details
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
LAMBDA_ARN="arn:aws:lambda:us-east-1:${ACCOUNT_ID}:function:create-bug-report"
ROLE_NAME="BedrockAgentClassicRole-Udacity"

echo "1. Creating IAM Trust Policy..."
cat << 'EOF' > trust-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "bedrock.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

echo "2. Creating IAM Role..."
aws iam create-role --role-name ${ROLE_NAME} --assume-role-policy-document file://trust-policy.json

echo "3. Attaching Permissions..."
cat << 'EOF' > agent-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    { "Effect": "Allow", "Action": "bedrock:InvokeModel", "Resource": "*" },
    { "Effect": "Allow", "Action": "lambda:InvokeFunction", "Resource": "*" }
  ]
}
EOF
aws iam put-role-policy --role-name ${ROLE_NAME} --policy-name BedrockAgentPolicy --policy-document file://agent-policy.json

echo "Waiting 10 seconds for IAM propagation..."
sleep 10

echo "4. Creating Bedrock Agent Classic..."
AGENT_ID=$(aws bedrock-agent create-agent \
  --agent-name BugReportAgent \
  --foundation-model "amazon.nova-lite-v1:0" \
  --agent-resource-role-arn "arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}" \
  --instruction "You are a technical support agent for an online shop. Your job is to help customers report bugs and to create a bug report ticket. To create a ticket, you must invoke the create_bug_report tool. The tool requires a 'description' of the bug. It also accepts 'stepsToReproduce' and 'environment', which are optional. If the user has not provided steps to reproduce or their environment (like browser or OS), politely ask them for these details once. If they do not know, proceed to create the ticket with the description they provided. Once the ticket is created, confirm the action with the user and provide them with their new ticket ID." \
  --region us-east-1 \
  --query 'agent.agentId' --output text)
echo "Created Agent ID: $AGENT_ID"

echo "5. Creating Action Group Schema..."
cat << 'EOF' > schema.json
{
  "functions": [
    {
      "name": "create_bug_report",
      "description": "Creates a ticket in the database for a customer bug report.",
      "parameters": {
        "description": { "type": "string", "description": "Description of the bug", "required": true },
        "stepsToReproduce": { "type": "string", "description": "Steps to follow to reproduce the issue", "required": false },
        "environment": { "type": "string", "description": "User environment", "required": false }
      },
      "requireConfirmation": "DISABLED"
    }
  ]
}
EOF

echo "6. Attaching Action Group (Lambda)..."
aws bedrock-agent create-agent-action-group \
  --agent-id ${AGENT_ID} \
  --agent-version DRAFT \
  --action-group-name bug-report-actions \
  --action-group-state ENABLED \
  --action-group-executor lambda="${LAMBDA_ARN}" \
  --function-schema file://schema.json \
  --region us-east-1 > /dev/null

echo "7. Preparing Agent..."
aws bedrock-agent prepare-agent --agent-id ${AGENT_ID} --region us-east-1 > /dev/null
sleep 5

echo "8. Creating Agent Alias..."
aws bedrock-agent create-agent-alias --agent-id ${AGENT_ID} --agent-alias-name v1 --region us-east-1 > /dev/null

echo "SUCCESS! Return to Bedrock Flows, refresh the page, and select 'BugReportAgent'."
