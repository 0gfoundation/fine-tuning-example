# 0G Compute Network - Fine-Tuning Guide

Fine-tune LLMs on the [0G decentralized compute network](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/overview) using TEE-secured providers.

> This guide covers the [0G Galileo Testnet](https://docs.0g.ai/developer-hub/testnet/testnet-overview) (Chain ID: 16602). Fine-tuning is not yet available on [mainnet](https://docs.0g.ai/developer-hub/mainnet/mainnet-overview).

## Prerequisites

1. **Node.js** >= 22.0.0
2. **npm** or **pnpm** package manager
3. **Ethereum Wallet** with private key
4. **A0GI Tokens** — get from the [testnet faucet](https://faucet.0g.ai) (0.1 0G/day, more via [Discord](https://discord.gg/0glabs))

## Available Models

| Model | Price |
|-------|-------|
| Qwen2.5-0.5B-Instruct | 0.5 0G per million tokens |
| Qwen3-32B | 4 0G per million tokens |

## Quick Start

### 1. Install CLI

```bash
npm install -g @0glabs/0g-serving-broker
0g-compute-cli setup-network
0g-compute-cli login
```

### 2. Find a Provider

```bash
0g-compute-cli fine-tuning list-providers
```

### 3. Fund Your Account

```bash
# Deposit to your ledger
0g-compute-cli deposit --amount 3

# Transfer to provider's fine-tuning sub-account (IMPORTANT: --service fine-tuning)
0g-compute-cli transfer-fund --provider <PROVIDER_ADDRESS> --amount 2 --service fine-tuning
```

> **Critical:** You must use `--service fine-tuning` or funds go to the inference sub-account.

### 4. Create Fine-Tuning Task

**Option A — Local dataset (recommended):**
```bash
0g-compute-cli fine-tuning create-task \
  --provider <PROVIDER_ADDRESS> \
  --model Qwen2.5-0.5B-Instruct \
  --dataset-path ./dataset/train.jsonl \
  --config-path ./config/training_config.json
```

**Option B — Pre-uploaded dataset:**
```bash
# Upload first
0g-compute-cli fine-tuning upload --data-path ./dataset/train.jsonl

# Then create task with root hash
0g-compute-cli fine-tuning create-task \
  --provider <PROVIDER_ADDRESS> \
  --model Qwen2.5-0.5B-Instruct \
  --dataset <ROOT_HASH> \
  --config-path ./config/training_config.json
```

### 5. Monitor Progress

```bash
0g-compute-cli fine-tuning get-task --provider <PROVIDER_ADDRESS> --task <TASK_ID>
0g-compute-cli fine-tuning get-log --provider <PROVIDER_ADDRESS> --task <TASK_ID>
```

**Task States:** `Init → SettingUp → SetUp → Training → Trained → Delivering → Delivered → UserAcknowledged → Finished`

### 6. Download & Decrypt Model

```bash
# Download (48-hour deadline after Delivered state)
0g-compute-cli fine-tuning acknowledge-model \
  --provider <PROVIDER_ADDRESS> \
  --task-id <TASK_ID> \
  --data-path ./models/

# Decrypt (wait ~1 minute after acknowledge for settlement)
0g-compute-cli fine-tuning decrypt-model \
  --provider <PROVIDER_ADDRESS> \
  --task-id <TASK_ID> \
  --encrypted-model ./models/lora_model_<TASK_ID>.zip \
  --output ./models/decrypted.zip
```

### 7. Use the Fine-Tuned Model

The output is a LoRA adapter. Extract and load it:

```bash
cd models && unzip decrypted.zip -d lora_adapter
python scripts/inference.py --adapter ./models/lora_adapter/output_model
```

```python
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import PeftModel
import torch

base_model = AutoModelForCausalLM.from_pretrained(
    "Qwen/Qwen2.5-0.5B-Instruct",
    torch_dtype=torch.bfloat16,
    device_map="auto",
)
model = PeftModel.from_pretrained(base_model, "./lora_adapter/output_model")
tokenizer = AutoTokenizer.from_pretrained("./lora_adapter/output_model")
```

**Python dependencies:**
```
pip install torch transformers peft accelerate
```

---

## Dataset Format

JSONL format with one of three structures. Minimum 10 examples. UTF-8 encoding.

**Chat messages (recommended for instruction-tuned models):**
```json
{"messages": [{"role": "user", "content": "..."}, {"role": "assistant", "content": "..."}]}
```

**Instruction-Input-Output:**
```json
{"instruction": "...", "input": "...", "output": "..."}
```

**Text completion:**
```json
{"text": "..."}
```

---

## Training Configuration

Only use this template structure. Modify values only. Use decimal notation (no scientific notation).

```json
{
  "neftune_noise_alpha": 5,
  "num_train_epochs": 1,
  "per_device_train_batch_size": 2,
  "learning_rate": 0.0002,
  "max_steps": 3
}
```

---

## Fee Calculation

```
Training Fee = (tokenSize / 1,000,000) × pricePerMillionTokens × trainEpochs + Storage Reserve Fee
```

**Storage Reserve Fees:**
- Qwen2.5-0.5B-Instruct: 0.01 0G
- Qwen3-32B: 0.09 0G

**Example:** 10,000 tokens × 3 epochs on Qwen2.5-0.5B:
```
(10,000 / 1,000,000) × 0.5 × 3 + 0.01 = 0.025 0G
```

---

## Helper Script

This project includes a wrapper script for convenience:

```bash
./scripts/finetune.sh setup              # Install CLI
./scripts/finetune.sh login              # Connect wallet
./scripts/finetune.sh list-providers     # Find providers
./scripts/finetune.sh deposit 3          # Deposit funds
./scripts/finetune.sh transfer-fund <provider> 2  # Fund fine-tuning sub-account
./scripts/finetune.sh create-task <provider>       # Create task (uses local dataset)
./scripts/finetune.sh get-task <provider> <task>   # Check progress
./scripts/finetune.sh download-model <provider> <task>  # Download model
./scripts/finetune.sh decrypt-model <provider> <task>   # Decrypt model
```

---

## Troubleshooting

| Error | Solution |
|-------|----------|
| `MinimumDepositRequired` | Run `transfer-fund` with `--service fine-tuning` flag |
| Provider busy | Queue your task or try another provider |
| Decryption key error | Wait ~1 minute after acknowledge for settlement |
| Model download failed | You have 48 hours from `Delivered` state to download |

---

## References

- [0G Documentation](https://docs.0g.ai/)
- [Compute Network Overview](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/overview)
- [Fine-Tuning Docs](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/fine-tuning)
- [Testnet Setup](https://docs.0g.ai/developer-hub/testnet/testnet-overview) — Chain ID 16602, [Explorer](https://chainscan-galileo.0g.ai)
- [Mainnet Info](https://docs.0g.ai/developer-hub/mainnet/mainnet-overview) — Chain ID 16661, [Explorer](https://chainscan.0g.ai)
- [GitHub Issues](https://github.com/0glabs/0g-serving-user-broker/issues)
