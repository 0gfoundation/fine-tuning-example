import { createZGComputeNetworkBroker } from '@0gfoundation/0g-compute-ts-sdk';
import { Wallet, JsonRpcProvider } from 'ethers';
import dotenv from 'dotenv';

dotenv.config();

const RPC_URL = process.env.ZG_RPC_URL || 'https://evmrpc-testnet.0g.ai';

if (!process.env.PRIVATE_KEY || !process.env.PROVIDER_ADDRESS || !process.env.TASK_ID) {
  console.error('Error: Set PRIVATE_KEY, PROVIDER_ADDRESS, and TASK_ID in .env');
  process.exit(1);
}

const PRIVATE_KEY = process.env.PRIVATE_KEY;
const PROVIDER_ADDRESS = process.env.PROVIDER_ADDRESS;
const TASK_ID = process.env.TASK_ID;

async function main() {
  const provider = new JsonRpcProvider(RPC_URL);
  const signer = new Wallet(PRIVATE_KEY, provider);

  const broker = await createZGComputeNetworkBroker(signer);

  console.log(`Checking task ${TASK_ID}...\n`);

  const task = await broker.fineTuning!.getTask(PROVIDER_ADDRESS, TASK_ID);
  console.log('Task Details:');
  console.log(JSON.stringify(task, (key, value) =>
    typeof value === 'bigint' ? value.toString() : value
  , 2));

  console.log('\nProgress States: Init → SettingUp → SetUp → Training → Trained → Delivering → Delivered → Finished');
}

main().catch((e) => { console.error(e); process.exit(1); });
