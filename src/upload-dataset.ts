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

  // skipTx: true tells the SDK to skip the on-chain transaction if the file
  // already exists on storage (same content = same root hash), avoiding errors
  // when re-uploading the same dataset.
  const uploadOpts = {
    tags: '0x' as const,
    finalityRequired: true,
    taskSize: 10,
    expectedReplica: 1,
    skipTx: true,
    fee: BigInt(0),
  };

  const [tx, uploadErr] = await indexer.upload(zgFile, RPC_URL, signer, uploadOpts);

  await zgFile.close();

  if (uploadErr) {
    throw new Error(`Upload error: ${uploadErr}`);
  }

  console.log('\nDataset uploaded successfully!');
  console.log('-'.repeat(60));
  console.log(`  Root Hash: ${tx.rootHash || rootHash}`);
  if (tx.txHash) {
    console.log(`  TX Hash: ${tx.txHash}`);
  } else {
    console.log('  (file already existed on storage, no new transaction needed)');
  }
  console.log('-'.repeat(60));
  console.log('\nSave the Root Hash above for task creation!');
}

main().catch((e) => { console.error(e); process.exit(1); });
