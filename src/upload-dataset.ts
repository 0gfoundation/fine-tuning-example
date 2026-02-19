import { Indexer, ZgFile } from '@0glabs/0g-ts-sdk';
import { Wallet, JsonRpcProvider, formatEther } from 'ethers';
import dotenv from 'dotenv';
import path from 'path';

dotenv.config();

const RPC_URL = process.env.ZG_RPC_URL || 'https://evmrpc-testnet.0g.ai';
const INDEXER_RPC = 'https://indexer-storage-testnet-turbo.0g.ai';
const DATASET_PATH = path.join(__dirname, '../dataset/train.jsonl');

if (!process.env.PRIVATE_KEY) {
  console.error('Error: PRIVATE_KEY not set in .env file');
  process.exit(1);
}

const PRIVATE_KEY = process.env.PRIVATE_KEY;

async function main() {
  console.log('Connecting to 0G Testnet...');
  console.log(`  RPC: ${RPC_URL}`);
  console.log(`  Indexer: ${INDEXER_RPC}\n`);

  const provider = new JsonRpcProvider(RPC_URL);
  const signer = new Wallet(PRIVATE_KEY, provider);

  console.log(`Wallet: ${signer.address}`);

  const balance = await provider.getBalance(signer.address);
  console.log(`Balance: ${formatEther(balance)} A0GI\n`);

  const indexer = new Indexer(INDEXER_RPC);

  console.log(`Uploading dataset: ${DATASET_PATH}`);
  console.log('  This may take a few minutes...\n');

  const zgFile = await ZgFile.fromFilePath(DATASET_PATH);
  const [tree, treeErr] = await zgFile.merkleTree();

  if (treeErr) {
    throw new Error(`Merkle tree error: ${treeErr}`);
  }

  // The root hash is a unique fingerprint of your file on 0G's decentralized storage
  const rootHash = tree.rootHash();
  console.log(`  Merkle Root: ${rootHash}`);

  const [tx, uploadErr] = await indexer.upload(zgFile, RPC_URL, signer);

  await zgFile.close();

  if (uploadErr) {
    const errMsg = String(uploadErr);
    // The flow contract reverts if the same file (same root hash) is submitted twice.
    // This is expected — the file already exists on-chain, so we can reuse the root hash.
    if (errMsg.includes('execution reverted') || errMsg.includes('CALL_EXCEPTION')) {
      console.log('\nDataset already exists on 0G Storage (same file was previously uploaded).');
      console.log('-'.repeat(60));
      console.log(`  Root Hash: ${rootHash}`);
      console.log('-'.repeat(60));
      console.log('\nUse this Root Hash for task creation — no need to re-upload.');
      return;
    }
    throw new Error(`Upload error: ${uploadErr}`);
  }

  console.log('\nDataset uploaded successfully!');
  console.log('-'.repeat(60));
  console.log(`  Root Hash: ${tx.rootHash}`);
  console.log(`  TX Hash: ${tx.txHash}`);
  console.log('-'.repeat(60));
  console.log('\nSave the Root Hash above for task creation!');
}

main().catch((e) => { console.error(e); process.exit(1); });
