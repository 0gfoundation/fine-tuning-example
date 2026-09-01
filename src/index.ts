import { createZGComputeNetworkBroker } from '@0gfoundation/0g-compute-ts-sdk';
import { Wallet, JsonRpcProvider, formatEther } from 'ethers';
import dotenv from 'dotenv';

dotenv.config();

const RPC_URL = process.env.ZG_RPC_URL || 'https://evmrpc-testnet.0g.ai';

if (!process.env.PRIVATE_KEY) {
  console.error('Error: PRIVATE_KEY not set in .env file');
  process.exit(1);
}

const PRIVATE_KEY = process.env.PRIVATE_KEY;

async function main() {
  console.log('Connecting to the 0G network...');
  console.log(`  RPC: ${RPC_URL}\n`);

  const provider = new JsonRpcProvider(RPC_URL);
  const signer = new Wallet(PRIVATE_KEY, provider);

  console.log(`Wallet Address: ${signer.address}\n`);

  const balance = await provider.getBalance(signer.address);
  console.log(`Balance: ${formatEther(balance)} 0G\n`);

  console.log('Creating broker...');
  const broker = await createZGComputeNetworkBroker(signer);

  // List providers
  console.log('\nAvailable Fine-Tuning Providers:');
  console.log('-'.repeat(60));

  const providers = await broker.fineTuning!.listService();

  if (providers.length === 0) {
    console.log('  No providers found');
  } else {
    for (const p of providers) {
      console.log(`\n  Provider: ${p.provider}`);
      console.log(`  URL: ${p.url}`);
      // pricePerToken is quoted in neuron per byte of dataset (1 0G = 1e18 neuron).
      console.log(`  Price per byte in dataset: ${formatEther(p.pricePerToken)} 0G`);
      console.log(`  Models: ${p.models.join(', ') || '(predefined models only)'}`);
      console.log(`  Occupied: ${p.occupied}`);
    }
  }

  // List models
  console.log('\n\nAvailable Models:');
  console.log('-'.repeat(60));

  const models = await broker.fineTuning!.listModel();
  console.log(JSON.stringify(models, null, 2));
}

main().catch((e) => { console.error(e); process.exit(1); });
