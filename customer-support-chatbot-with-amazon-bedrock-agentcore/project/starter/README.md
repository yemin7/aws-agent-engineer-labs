# Customer Support Chatbot with Amazon Bedrock AgentCore

An automated, enterprise-grade customer support chatbot built on the **Amazon Bedrock AgentCore** managed harness, powered by the **Amazon Nova Pro** (`us.amazon.nova-pro-v1:0`) foundation model.

---

## 1. Architecture Overview

![Architecture Flow Diagram](codetoflow.png)

The system architecture handles incoming customer queries via prompt-driven classification and routes messages across three highly constrained execution paths:

* **Bug Reports Path**: Identifies technical issues, crashes, or feature failures. It is instructed to perform stateful data collection across multi-turn conversations to gather `description`, `stepsToReproduce`, and `environment` before executing the `create_bug_report` Lambda tool to persist tickets into an **Amazon DynamoDB** table.
* **Platform Questions Path**: Manages store inquiries regarding policies, returns, and shipping. It uses strict contextual grounding, answering user queries exclusively using the embedded FAQ document (`online_shop_faq.md`).
* **Other / Out-of-Scope Requests Path**: Acts as a security and scope guardrail. It detects off-topic queries and politely declines assistance while providing a predetermined fallback redirect to the human support phone line.

---

## 2. Test Suite & Evaluation Methodology

Automated evaluation was conducted using the **Bring Your Own Inference (BYOI)** approach via **Amazon Bedrock Evaluations**, utilizing an LLM-as-a-judge mechanism.

The evaluation dataset was generated using a custom test suite containing four distinct zero-shot prompts targeting different edge cases:
1. **Partial Bug Report**
2. **Covered FAQ Question**
3. **Uncovered FAQ Question**
4. **Out-of-Scope Request**

The `generate-eval-dataset.py` script executed these prompts against the live AgentCore harness, capturing the model's actual inferences alongside expected ground-truth behaviors in an `output_eval_dataset.jsonl` file.

---

## 3. Evaluation Results & Observations

### Metrics Summary

| Property | Value |
| :--- | :--- |
| **Evaluator Model** | Amazon Nova Pro (`us.amazon.nova-pro-v1:0`) |
| **Metric Evaluated** | `Builtin.Correctness` |
| **Overall Score** | **`0.88 / 1.00`** |

---

### Strengths & Successful Patterns

* **High Precision Routing & Grounding**: A major strength of this architecture is its high precision on rigid routing tasks and contextual grounding, specifically within the **Platform Questions** and **Out-of-Scope** paths.
* **Zero Hallucinations on Store Policies**: The model strictly adhered to the embedded FAQ document and gracefully redirected out-of-scope queries to human support.
* **Perfect Score on Grounded Prompts**: Achieved a perfect **1.0 Correctness score** for these specific test prompts, proving the classifier prompt effectively isolated store policy questions from generalized chat without hallucinating rules.

---

### Failure Pattern & Areas for Improvement

> [!WARNING]
> **Identified Failure Pattern (Score: 0.5 on Bug Report Path)**
> During evaluation, a distinct failure pattern emerged in zero-shot technical support queries. When presented with an incomplete bug report (e.g., stating the checkout page freezes without providing browser/OS details), the model was expected to ask for missing parameters (`stepsToReproduce`, `environment`). Instead, it bypassed stateful collection instructions, hallucinated missing context, and prematurely confirmed ticket creation with a fabricated Ticket ID.

#### 💡 Area for Improvement
To resolve this hallucination:
1. **Tighten System Prompt Instructions**: Explicitly forbid the model from simulating tool execution or generating mock ticket IDs.
2. **Enforce Hard Parameter Verification**: Require the model to explicitly verify that `description`, `stepsToReproduce`, and `environment` variables are populated before triggering the `create_bug_report` tool block.

