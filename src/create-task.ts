import { createZGComputeNetworkBroker } from '@0gfoundation/0g-compute-ts-sdk';
import { Wallet, JsonRpcProvider } from 'ethers';
import dotenv from 'dotenv';
import path from 'path';

dotenv.config();

const RPC_URL = process.env.ZG_RPC_URL || 'https://evmrpc-testnet.0g.ai';
const MODEL = 'Qwen2.5-0.5B-Instruct';
const CONFIG_PATH = path.join(__dirname, '../config/training_config.json');

if (!process.env.PRIVATE_KEY) {
  console.error('Error: PRIVATE_KEY not set in .env file');
  process.exit(1);
}

if (!process.env.PROVIDER_ADDRESS) {
  console.error('Error: PROVIDER_ADDRESS not set in .env file');
  console.error('Run "npm run list-providers" to find available providers');
  process.exit(1);
}

if (!process.env.DATASET_HASH) {
  console.error('Error: DATASET_HASH not set in .env file');
  console.error('Run "npm run upload-dataset" first to get the root hash');
  process.exit(1);
}

const PRIVATE_KEY = process.env.PRIVATE_KEY;
const PROVIDER_ADDRESS = process.env.PROVIDER_ADDRESS;
const DATASET_HASH = process.env.DATASET_HASH;

async function main() {
  console.log('Connecting to the 0G network...\n');

  const provider = new JsonRpcProvider(RPC_URL);
  const signer = new Wallet(PRIVATE_KEY, provider);

  console.log(`Wallet: ${signer.address}`);
  console.log(`Model: ${MODEL}`);
  console.log(`Dataset: ${DATASET_HASH}`);
  console.log(`Provider: ${PROVIDER_ADDRESS}\n`);

  const broker = await createZGComputeNetworkBroker(signer);

  console.log('Creating fine-tuning task...\n');

  try {
    const taskId = await broker.fineTuning!.createTask(
      PROVIDER_ADDRESS,
      MODEL,
      DATASET_HASH,
      CONFIG_PATH
    );

    console.log(`Task created successfully!`);
    console.log(`  Task ID: ${taskId}`);
    console.log(`\nMonitor progress with:`);
    console.log(`  npm run get-task`);
  } catch (error: unknown) {
    console.error('Error creating task:');
    const message = error instanceof Error ? error.message : String(error);
    console.error(`  ${message}`);

    if (message.includes('Minimum')) {
      console.log('\nHint: Transfer funds to the provider fine-tuning sub-account:');
      console.log(`  0g-compute-cli transfer-fund --provider ${PROVIDER_ADDRESS} --amount 2 --service fine-tuning`);
    }
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
