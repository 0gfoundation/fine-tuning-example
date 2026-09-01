#!/bin/bash

# 0G Fine-Tuning Workflow Script
# Uses the official 0g-compute-cli for all operations

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Directories
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
DATASET_DIR="$PROJECT_DIR/dataset"
CONFIG_DIR="$PROJECT_DIR/config"
MODELS_DIR="$PROJECT_DIR/models"

# Configuration
# Qwen2.5-0.5B-Instruct is available on both testnet and mainnet.
# Qwen3-32B is mainnet only. Override with: MODEL=Qwen3-32B ./scripts/finetune.sh ...
MODEL="${MODEL:-Qwen2.5-0.5B-Instruct}"
CONFIG_PATH="$CONFIG_DIR/training_config.json"

# Optional per-command network override. The CLI otherwise uses whatever
# `0g-compute-cli setup-network` selected (check it with `show-network`).
#   Testnet: export ZG_RPC_URL=https://evmrpc-testnet.0g.ai
#   Mainnet: export ZG_RPC_URL=https://evmrpc.0g.ai
RPC_ARGS=()
if [ -n "${ZG_RPC_URL:-}" ]; then
    RPC_ARGS=(--rpc "$ZG_RPC_URL")
fi

print_step() {
    echo -e "\n${BLUE}==== $1 ====${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# Check if 0g-compute-cli is installed
check_cli() {
    if ! command -v 0g-compute-cli &> /dev/null; then
        print_error "0g-compute-cli not found!"
        echo "Install it with: npm install -g @0gfoundation/0g-compute-ts-sdk"
        exit 1
    fi
}

case "$1" in
    "setup")
        print_step "Installing 0G Compute CLI"

        if command -v pnpm &> /dev/null; then
            pnpm install -g @0gfoundation/0g-compute-ts-sdk
        else
            npm install -g @0gfoundation/0g-compute-ts-sdk
        fi
        print_success "CLI installed!"

        print_step "Setting up network"
        0g-compute-cli setup-network
        print_success "Network configured!"

        echo -e "\n${YELLOW}Next step: Run './scripts/finetune.sh login' to connect your wallet${NC}"
        ;;

    "login")
        print_step "Logging in with wallet"
        check_cli
        0g-compute-cli login
        print_success "Logged in!"
        ;;

    "list-providers")
        print_step "Listing Available Providers"
        check_cli
        0g-compute-cli fine-tuning list-providers ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "list-models")
        print_step "Listing Available Models"
        check_cli
        0g-compute-cli fine-tuning list-models ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "check-balance")
        print_step "Checking Account Balance"
        check_cli
        0g-compute-cli get-account ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "deposit")
        print_step "Depositing Funds"
        check_cli

        if [ -z "$2" ]; then
            print_error "Please specify amount: ./scripts/finetune.sh deposit <amount>"
            exit 1
        fi

        0g-compute-cli deposit --amount "$2" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        print_success "Deposited $2 0G"
        ;;

    "transfer-fund")
        print_step "Transferring Funds to Provider Fine-Tuning Sub-Account"
        check_cli

        if [ -z "$2" ] || [ -z "$3" ]; then
            print_error "Usage: ./scripts/finetune.sh transfer-fund <provider_address> <amount>"
            exit 1
        fi

        0g-compute-cli transfer-fund --provider "$2" --amount "$3" --service fine-tuning ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        print_success "Transferred $3 0G to provider $2 (fine-tuning sub-account)"
        ;;

    "verify-provider")
        print_step "Verifying Provider TEE"
        check_cli

        if [ -z "$2" ]; then
            print_error "Please specify provider: ./scripts/finetune.sh verify-provider <address>"
            exit 1
        fi

        0g-compute-cli fine-tuning verify --provider "$2" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        print_success "Provider verified!"
        ;;

    "upload-dataset")
        print_step "Uploading Dataset to 0G Storage"
        check_cli

        if [ ! -f "$DATASET_DIR/train.jsonl" ]; then
            print_error "Dataset not found at: $DATASET_DIR/train.jsonl"
            exit 1
        fi

        0g-compute-cli fine-tuning upload --data-path "$DATASET_DIR/train.jsonl" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}

        echo -e "\n${YELLOW}IMPORTANT: Save the Root Hash above! You'll need it for task creation.${NC}"
        ;;

    "create-task")
        print_step "Creating Fine-Tuning Task"
        check_cli

        if [ -z "$2" ]; then
            print_error "Usage: ./scripts/finetune.sh create-task <provider_address>"
            echo ""
            echo "Options:"
            echo "  With local dataset (recommended):"
            echo "    ./scripts/finetune.sh create-task <provider>"
            echo ""
            echo "  With pre-uploaded dataset:"
            echo "    ./scripts/finetune.sh create-task <provider> <dataset_root_hash>"
            exit 1
        fi

        PROVIDER="$2"

        if [ -z "$3" ]; then
            # Option A: Upload dataset as part of task creation
            echo "Using local dataset: $DATASET_DIR/train.jsonl"
            0g-compute-cli fine-tuning create-task \
                --provider "$PROVIDER" \
                --model "$MODEL" \
                --dataset-path "$DATASET_DIR/train.jsonl" \
                --config-path "$CONFIG_PATH" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        else
            # Option B: Use pre-uploaded dataset hash
            DATASET_HASH="$3"
            echo "Using pre-uploaded dataset: $DATASET_HASH"
            0g-compute-cli fine-tuning create-task \
                --provider "$PROVIDER" \
                --model "$MODEL" \
                --dataset "$DATASET_HASH" \
                --config-path "$CONFIG_PATH" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        fi

        echo -e "\n${YELLOW}IMPORTANT: Save the Task ID above!${NC}"
        ;;

    "get-task")
        print_step "Getting Task Details"
        check_cli

        if [ -z "$2" ] || [ -z "$3" ]; then
            print_error "Usage: ./scripts/finetune.sh get-task <provider> <task_id>"
            exit 1
        fi

        0g-compute-cli fine-tuning get-task --provider "$2" --task "$3" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "get-log")
        print_step "Getting Training Logs"
        check_cli

        if [ -z "$2" ] || [ -z "$3" ]; then
            print_error "Usage: ./scripts/finetune.sh get-log <provider> <task_id>"
            exit 1
        fi

        0g-compute-cli fine-tuning get-log --provider "$2" --task "$3" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "list-tasks")
        print_step "Listing Tasks"
        check_cli

        if [ -z "$2" ]; then
            print_error "Please specify provider: ./scripts/finetune.sh list-tasks <provider>"
            exit 1
        fi

        0g-compute-cli fine-tuning list-tasks --provider "$2" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}
        ;;

    "download-model")
        print_step "Downloading Trained Model"
        check_cli

        if [ -z "$2" ] || [ -z "$3" ]; then
            print_error "Usage: ./scripts/finetune.sh download-model <provider> <task_id>"
            exit 1
        fi

        mkdir -p "$MODELS_DIR"

        # --data-path must be a FILE path, not a directory. The CLI writes the
        # encrypted model to exactly this path, and decrypt-model has to be
        # given the same path back.
        ENCRYPTED_MODEL="$MODELS_DIR/encrypted_model_$3.bin"

        0g-compute-cli fine-tuning acknowledge-model \
            --provider "$2" \
            --task-id "$3" \
            --data-path "$ENCRYPTED_MODEL" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}

        print_success "Encrypted model downloaded to: $ENCRYPTED_MODEL"
        echo -e "\n${YELLOW}You have 48 hours from task completion to download the model.${NC}"
        ;;

    "decrypt-model")
        print_step "Decrypting Model"
        check_cli

        if [ -z "$2" ] || [ -z "$3" ]; then
            print_error "Usage: ./scripts/finetune.sh decrypt-model <provider> <task_id>"
            exit 1
        fi

        TASK_ID="$3"

        # Same file path that download-model passed to --data-path.
        ENCRYPTED_MODEL="$MODELS_DIR/encrypted_model_${TASK_ID}.bin"
        DECRYPTED_MODEL="$MODELS_DIR/model_output_${TASK_ID}.zip"

        if [ ! -f "$ENCRYPTED_MODEL" ]; then
            print_error "No downloaded model found at: $ENCRYPTED_MODEL"
            print_warning "Run 'download-model <provider> <task_id>' first. Available files:"
            ls -la "$MODELS_DIR/" 2>/dev/null || true
            exit 1
        fi

        echo "Decrypting: $ENCRYPTED_MODEL"
        echo "The task must have reached 'Finished' (about 1 minute after acknowledge-model)."

        0g-compute-cli fine-tuning decrypt-model \
            --provider "$2" \
            --task-id "$TASK_ID" \
            --encrypted-model "$ENCRYPTED_MODEL" \
            --output "$DECRYPTED_MODEL" ${RPC_ARGS[@]+"${RPC_ARGS[@]}"}

        print_success "Model decrypted to: $DECRYPTED_MODEL"
        echo -e "\nExtract the LoRA adapter:"
        echo "  unzip \"$DECRYPTED_MODEL\" -d \"$MODELS_DIR/lora_adapter\""
        ;;

    *)
        echo "0G Fine-Tuning Workflow Script"
        echo ""
        echo "Usage: ./scripts/finetune.sh <command> [options]"
        echo ""
        echo "Environment overrides:"
        echo "  ZG_RPC_URL   Target a network for this run without re-running setup-network"
        echo "               testnet: https://evmrpc-testnet.0g.ai  mainnet: https://evmrpc.0g.ai"
        echo "  MODEL        Base model to fine-tune (default: Qwen2.5-0.5B-Instruct)"
        echo ""
        echo "Setup Commands:"
        echo "  setup                                         Install CLI and configure network"
        echo "  login                                         Connect wallet"
        echo ""
        echo "Discovery Commands:"
        echo "  list-providers                                List available fine-tuning providers"
        echo "  list-models                                   List available pre-trained models"
        echo "  verify-provider <address>                     Verify provider TEE attestation"
        echo ""
        echo "Account Commands:"
        echo "  check-balance                                 Check account balance"
        echo "  deposit <amount>                              Deposit 0G tokens"
        echo "  transfer-fund <provider> <amount>             Transfer to provider fine-tuning sub-account"
        echo ""
        echo "Dataset Commands:"
        echo "  upload-dataset                                Upload train.jsonl to 0G Storage"
        echo ""
        echo "Task Commands:"
        echo "  create-task <provider> [dataset_hash]         Create fine-tuning task"
        echo "  list-tasks <provider>                         List all tasks"
        echo "  get-task <provider> <task_id>                 Get task details & progress"
        echo "  get-log <provider> <task_id>                  Get training logs"
        echo ""
        echo "Model Commands:"
        echo "  download-model <provider> <task_id>           Download trained model (48h deadline)"
        echo "  decrypt-model <provider> <task_id>            Decrypt trained model"
        echo ""
        echo "Models: Qwen2.5-0.5B-Instruct (testnet + mainnet) | Qwen3-32B (mainnet only)"
        echo ""
        echo "Task Progress States:"
        echo "  Init → SettingUp → SetUp → Training → Trained → Delivering → Delivered → Finished"
        echo ""
        echo "Workflow:"
        echo "  1. ./scripts/finetune.sh setup"
        echo "  2. ./scripts/finetune.sh login"
        echo "  3. ./scripts/finetune.sh list-providers"
        echo "  4. ./scripts/finetune.sh deposit 3"
        echo "  5. ./scripts/finetune.sh transfer-fund <provider> 2"
        echo "  6. ./scripts/finetune.sh create-task <provider>"
        echo "  7. ./scripts/finetune.sh get-task <provider> <task_id>    # poll until Delivered"
        echo "  8. ./scripts/finetune.sh download-model <provider> <task_id>"
        echo "  9. ./scripts/finetune.sh decrypt-model <provider> <task_id>"
        echo " 10. unzip models/model_output_<task_id>.zip -d models/lora_adapter"
        echo " 11. python scripts/inference.py  # test your fine-tuned model"
        ;;
esac
