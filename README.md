# 0G Fine-Tuning Example

Fine-tune LLMs on the [0G decentralized compute network](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/overview) using TEE-secured GPU providers.

## What is this?

Instead of fine-tuning a model on your own GPU (or paying a centralized cloud like AWS), [0G](https://docs.0g.ai/) lets you send your dataset to a **decentralized network of GPU providers**. These providers run your training inside a **TEE (Trusted Execution Environment)** — a hardware-level secure enclave that ensures your data and model stay private, even from the provider themselves. The network is [cheaper](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/overview) than traditional cloud providers.

**How it works:**

```
You (dataset + config)
  |
  v
0G Network --- finds a GPU provider with TEE hardware
  |
  v
Provider trains your model inside a secure enclave
  |
  v
Encrypted model returned to you --- only your wallet can decrypt it
```

**Key concepts:**
- **Provider** — A GPU node on the 0G network that runs fine-tuning jobs inside TEE hardware
- **LoRA adapter** — The fine-tuning output. A small (few MB) add-on layer that modifies the base model's behavior. You load it on top of the original model to get your customized version
- **Ledger** — Your on-chain balance in the 0G system. You deposit tokens here, then transfer to a provider's sub-account before creating tasks
- **Sub-account** — A per-provider, per-service escrow. Funds transferred with `--service fine-tuning` can only be used for fine-tuning (not inference)

## Prerequisites

- **Node.js** >= 22.0.0
- **EVM wallet** funded with 0G tokens ([testnet faucet](https://faucet.0g.ai), more via [Discord](https://discord.gg/0glabs)), see [testnet setup](https://docs.0g.ai/developer-hub/testnet/testnet-overview). You can export your private key from [MetaMask](https://support.metamask.io/managing-my-wallet/secret-recovery-phrase-and-private-keys/how-to-export-an-accounts-private-key/) or any EVM-compatible wallet
- **Python** >= 3.10 (only needed for running the fine-tuned model locally)

## Networks

Fine-tuning is live on **both** the Galileo testnet and 0G mainnet. The values below were read from the network with `0g-compute-cli fine-tuning list-providers` and `list-models`:

| | Galileo Testnet | Mainnet |
|---|---|---|
| Chain ID | 16602 | 16661 |
| RPC | `https://evmrpc-testnet.0g.ai` | `https://evmrpc.0g.ai` |
| Storage indexer | `https://indexer-storage-testnet-turbo.0g.ai` | `https://indexer-storage-turbo.0g.ai` |
| Fine-tuning provider | `0xA02b95Aa6886b1116C4f334eDe00381511E31A09` | `0x940b4a101CaBa9be04b16A7363cafa29C1660B0d` |
| Price per byte in dataset | 0.0000008 0G | 0.0000005 0G |
| Models | Qwen2.5-0.5B-Instruct | Qwen2.5-0.5B-Instruct, Qwen3-32B |
| Explorer | [chainscan-galileo.0g.ai](https://chainscan-galileo.0g.ai) | [chainscan.0g.ai](https://chainscan.0g.ai) |

Provider addresses and prices can change. Re-run `list-providers` rather than hardcoding the values above.

### Which network this example targets, and how to switch

**This example targets the Galileo testnet by default.** `.env.example` sets `ZG_RPC_URL=https://evmrpc-testnet.0g.ai`, and the demo model `Qwen2.5-0.5B-Instruct` exists on both networks.

To switch:

1. Point the CLI at the network with `0g-compute-cli setup-network` (confirm with `0g-compute-cli show-network`). Every CLI command also accepts a one-off `--rpc <url>`.
2. For the TypeScript examples in `src/` and the helper script, set `ZG_RPC_URL` in `.env` (and `ZG_INDEXER_URL` for `npm run upload-dataset`) to the values in the table above.
3. Pick a provider address from `list-providers` on that network. Testnet and mainnet providers are different addresses, and funds deposited on one network do not exist on the other.
4. `Qwen3-32B` only exists on mainnet. Selecting it against testnet will fail.

## Setup

```bash
# Install the 0G Compute CLI globally
# (this package was renamed from @0glabs/0g-serving-broker, which is now deprecated on npm)
npm install -g @0gfoundation/0g-compute-ts-sdk

# Configure network and login with your wallet
0g-compute-cli setup-network
0g-compute-cli login

# Clone this repo and install dependencies
git clone <this-repo>
cd 0g-fine-tuning-example
npm install
cp .env.example .env
# Edit .env and add your PRIVATE_KEY
```

## Workflow

### Step 1: Find a provider

```bash
0g-compute-cli fine-tuning list-providers
```

Add `--rpc https://evmrpc.0g.ai` to query mainnet instead. No wallet is needed for this command.

Example output (testnet):
```
┌────────────────────────────────┬────────────────────────────────────────────┐
│ Provider 1                     │ 0xA02b95Aa6886b1116C4f334eDe00381511E31A09 │
├────────────────────────────────┼────────────────────────────────────────────┤
│ Available                      │ ✓                                          │
├────────────────────────────────┼────────────────────────────────────────────┤
│ Price Per Byte in Dataset (0G) │ 0.000000800000000000                       │
└────────────────────────────────┴────────────────────────────────────────────┘
```

Copy the provider address. You'll need it for all subsequent commands.

### Step 2: Fund your account

This is a two-step process because 0G uses a ledger system:

```bash
# Step 2a: Deposit tokens from your wallet into the 0G ledger
0g-compute-cli deposit --amount 3

# Step 2b: Transfer from ledger to the provider's fine-tuning sub-account
# IMPORTANT: --service fine-tuning is required, otherwise funds go to inference
0g-compute-cli transfer-fund --provider <PROVIDER> --amount 2 --service fine-tuning
```

Why two steps? The ledger acts as an escrow — your funds are locked per-provider and per-service, so the provider can only charge you for the actual training job.

### Step 3: Create fine-tuning task

**Option A — Local dataset (recommended):**
```bash
0g-compute-cli fine-tuning create-task \
  --provider <PROVIDER> \
  --model Qwen2.5-0.5B-Instruct \
  --dataset-path ./dataset/train.jsonl \
  --config-path ./config/training_config.json
```

**Option B — Pre-uploaded dataset:**
```bash
# Upload first
0g-compute-cli fine-tuning upload --data-path ./dataset/train.jsonl

# Then create task with the root hash
0g-compute-cli fine-tuning create-task \
  --provider <PROVIDER> \
  --model Qwen2.5-0.5B-Instruct \
  --dataset <ROOT_HASH> \
  --config-path ./config/training_config.json
```

Example output:
```
Uploading dataset to TEE...
Dataset uploaded successfully
Verify provider...
Provider verified
Creating task...
Created Task ID: 6241bd0a-74d4-4542-b724-99375dc692fd
```

Save the Task ID.

### Step 4: Monitor progress

```bash
0g-compute-cli fine-tuning get-task --provider <PROVIDER> --task <TASK_ID>

# View training logs (loss, steps, etc.)
0g-compute-cli fine-tuning get-log --provider <PROVIDER> --task <TASK_ID>
```

Task progresses through these states:
```
Init → SettingUp → SetUp → Training → Trained → Delivering → Delivered → UserAcknowledged → Finished
```

Wait until it reaches **Delivered** before proceeding. With the demo config, training takes ~7 minutes. Production jobs with more epochs/data may take 30 minutes to several hours depending on dataset size and model.

### Step 5: Download and decrypt model

You have a **48-hour window** after `Delivered` to download, or you lose access.

`--data-path` must be a **file path, not a directory**. The CLI writes the encrypted model to exactly the path you give it, and `decrypt-model` has to be handed that same path back.

```bash
# Download the encrypted model to a file path you choose
0g-compute-cli fine-tuning acknowledge-model \
  --provider <PROVIDER> --task-id <TASK_ID> \
  --data-path ./models/encrypted_model_<TASK_ID>.bin

# Wait ~1 minute for on-chain settlement (get-task shows "Finished"), then decrypt.
# --encrypted-model is the same file path used above, and --output is a .zip.
0g-compute-cli fine-tuning decrypt-model \
  --provider <PROVIDER> --task-id <TASK_ID> \
  --encrypted-model ./models/encrypted_model_<TASK_ID>.bin \
  --output ./models/model_output_<TASK_ID>.zip

# Extract the LoRA adapter
unzip ./models/model_output_<TASK_ID>.zip -d ./models/lora_adapter
```

### Step 6: Run inference with your fine-tuned model

```bash
pip install -r requirements.txt
python scripts/inference.py --adapter ./models/lora_adapter/output_model
```

The script loads the base Qwen model from HuggingFace, applies your LoRA adapter on top, and runs test prompts. Example output:

```
Prompt: Review this product: Absolutely wonderful experience from start to finish.
Response: This is a positive review. The customer had an excellent experience...
```

Or load the adapter directly in Python:

```python
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import PeftModel
import torch

base_model = AutoModelForCausalLM.from_pretrained(
    "Qwen/Qwen2.5-0.5B-Instruct",
    torch_dtype=torch.bfloat16,
    device_map="auto",
)
model = PeftModel.from_pretrained(base_model, "./models/lora_adapter/output_model")
tokenizer = AutoTokenizer.from_pretrained("./models/lora_adapter/output_model")
```

## Available Models

Listed with `0g-compute-cli fine-tuning list-models` (add `--rpc <url>` to pick the network):

| Model | Testnet | Mainnet | Use case |
|-------|---------|---------|----------|
| Qwen2.5-0.5B-Instruct | yes | yes | Small, fast, cheap. Good for testing |
| Qwen3-32B | no | yes | Large, powerful. For production quality |

Neither network currently advertises provider-specific models, so the "Provider's Model" section of the output is empty.

## Dataset Format

JSONL file with one JSON object per line. Minimum 10 examples. UTF-8 encoding. Three formats are supported:

```json
// Chat messages (recommended for instruction-tuned models)
{"messages": [{"role": "user", "content": "Classify this review: Great product!"}, {"role": "assistant", "content": "Positive review."}]}

// Instruction format
{"instruction": "Summarize this text", "input": "Long article here...", "output": "Brief summary."}

// Text completion
{"text": "Once upon a time in a land far away..."}
```

See the [Dataset Guide](dataset/README.md) for multi-turn examples, system prompts, tips for building your own dataset, and recommended dataset sizes per model.

## Training Configuration

The file `config/training_config.json` controls how training runs:

```json
{
  "neftune_noise_alpha": 5,
  "num_train_epochs": 3,
  "per_device_train_batch_size": 2,
  "learning_rate": 0.0002,
  "max_steps": 45
}
```

| Parameter | What it does | This repo's value |
|-----------|-------------|-------------------|
| `neftune_noise_alpha` | Adds noise during training to improve generalization ([paper](https://arxiv.org/abs/2310.05914)) | 5 |
| `num_train_epochs` | How many times to loop through the full dataset | 3 |
| `per_device_train_batch_size` | Samples processed at once per GPU | 2 |
| `learning_rate` | How fast the model updates weights (higher = faster but less stable) | 0.0002 |
| `max_steps` | Hard cap on training steps (overrides epochs if reached first) | 45 |

Training takes ~7 minutes with the demo dataset. To do a quick connectivity test, set `max_steps: 3` — results won't be meaningful but you'll verify the workflow works.

> **Tip:** For production fine-tuning, remove `max_steps` entirely and increase `num_train_epochs` to 3-5. Only modify values. Use decimal notation (no scientific notation like `5e-5`).

## Fee Calculation

The fee is calculated by the broker after your dataset is analyzed. Per the [fine-tuning docs](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/fine-tuning#fee-calculation):

```
Fee = (tokenSize / 1,000,000) x pricePerMillionTokens x trainEpochs + Storage Reserve
```

Storage reserves: Qwen2.5-0.5B = 0.01 0G, Qwen3-32B = 0.09 0G

Example: 10,000 tokens, 3 epochs, Qwen2.5-0.5B = `(10k/1M) x 0.5 x 3 + 0.01` = **0.025 0G**

The figure `list-providers` prints, "Price Per Byte in Dataset", is a separate provider-level quote: 0.0000008 0G on testnet and 0.0000005 0G on mainnet. Rather than estimating, run `get-task` after creating the task. It reports the exact `Fee (neuron)` charged before training starts.

## Project Structure

```
config/training_config.json   # Training hyperparameters
dataset/README.md             # Dataset format guide, tips, and size recommendations
dataset/train.jsonl           # Training data (30 sentiment review examples)
dataset/test.jsonl            # Test data (10 examples)
scripts/finetune.sh           # CLI workflow wrapper (convenience script)
scripts/inference.py          # Post-training LoRA inference (Python)
src/                          # TypeScript SDK examples (programmatic alternative to CLI)
models/                       # Output directory for trained models (git-ignored)
.env.example                  # Environment template
LICENSE                       # MIT license
requirements.txt              # Python dependencies for inference
```

## Helper Script

A bash wrapper is included if you prefer not to type full CLI commands:

```bash
./scripts/finetune.sh setup              # Install CLI + configure network
./scripts/finetune.sh login              # Connect wallet
./scripts/finetune.sh list-providers     # Find providers
./scripts/finetune.sh deposit 3          # Deposit funds
./scripts/finetune.sh transfer-fund <provider> 2
./scripts/finetune.sh create-task <provider>
./scripts/finetune.sh get-task <provider> <task_id>
./scripts/finetune.sh download-model <provider> <task_id>   # writes models/encrypted_model_<task_id>.bin
./scripts/finetune.sh decrypt-model <provider> <task_id>    # writes models/model_output_<task_id>.zip
```

Two environment overrides are honoured by every subcommand:

```bash
ZG_RPC_URL=https://evmrpc.0g.ai ./scripts/finetune.sh list-providers   # target mainnet
MODEL=Qwen3-32B ./scripts/finetune.sh create-task <provider>           # mainnet only
```

## Troubleshooting

| Error | Solution |
|-------|----------|
| `MinimumDepositRequired` | Run `transfer-fund` with `--service fine-tuning` flag |
| Provider busy | Queue your task or try another provider |
| Decryption key error | Wait ~1 minute after acknowledge for on-chain settlement |
| Model download failed | You have 48 hours from `Delivered` state to download |

## References

- [0G Documentation](https://docs.0g.ai/)
- [Compute Network Overview](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/overview)
- [Fine-Tuning Guide](https://docs.0g.ai/developer-hub/building-on-0g/compute-network/fine-tuning)
- [Testnet Setup](https://docs.0g.ai/developer-hub/testnet/testnet-overview) — Chain ID 16602, [Explorer](https://chainscan-galileo.0g.ai)
- [Mainnet Info](https://docs.0g.ai/developer-hub/mainnet/mainnet-overview) — Chain ID 16661, [Explorer](https://chainscan.0g.ai)
- [0G Compute TypeScript SDK on npm](https://www.npmjs.com/package/@0gfoundation/0g-compute-ts-sdk), which provides the `0g-compute-cli` binary
- [0G Compute TypeScript SDK on GitHub](https://github.com/0gfoundation/0g-compute-ts-sdk)
- [0G Storage TypeScript SDK on npm](https://www.npmjs.com/package/@0gfoundation/0g-storage-ts-sdk)

> The former packages `@0glabs/0g-serving-broker` and `@0glabs/0g-ts-sdk` are deprecated on npm. Use `@0gfoundation/0g-compute-ts-sdk` and `@0gfoundation/0g-storage-ts-sdk` instead.

## License

MIT. See [LICENSE](LICENSE).

