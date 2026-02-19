# Dataset Guide

This directory contains example datasets for fine-tuning on the 0G Compute Network.

## Files

| File | Examples | Purpose |
|------|----------|---------|
| `train.jsonl` | 30 | Training data — the model learns from these |
| `test.jsonl` | 10 | Test data — used to evaluate the fine-tuned model |

## Format Requirements

- **File type:** JSONL (JSON Lines) — one JSON object per line
- **Minimum examples:** 10
- **Encoding:** UTF-8
- **No trailing commas** or extra whitespace between lines

## Supported Formats

0G supports three dataset structures. Pick one format and use it consistently across your entire file.

### 1. Chat Messages (Recommended)

Best for instruction-tuned models like Qwen2.5-0.5B-Instruct and Qwen3-32B. Each example is a conversation between a user and an assistant.

```json
{"messages": [{"role": "user", "content": "Classify this review: Great product!"}, {"role": "assistant", "content": "Positive review."}]}
```

**Multi-turn conversations** are also supported:

```json
{"messages": [{"role": "system", "content": "You are a helpful assistant."}, {"role": "user", "content": "What is 2+2?"}, {"role": "assistant", "content": "4"}, {"role": "user", "content": "And 3+3?"}, {"role": "assistant", "content": "6"}]}
```

**With a system prompt:**

```json
{"messages": [{"role": "system", "content": "You are a sentiment classifier. Respond with only 'positive' or 'negative'."}, {"role": "user", "content": "I love this product!"}, {"role": "assistant", "content": "positive"}]}
```

### 2. Instruction Format

Good for task-specific fine-tuning where you have a clear instruction, optional input context, and expected output.

```json
{"instruction": "Summarize the following text", "input": "Long article text here...", "output": "Brief summary of the article."}
```

The `input` field can be empty for tasks that don't need additional context:

```json
{"instruction": "Write a haiku about coding", "input": "", "output": "Bugs in the program\nDebugging through the long night\nFinally it works"}
```

### 3. Text Completion

For continued pre-training or simple text generation. The model learns to predict the next tokens.

```json
{"text": "The quick brown fox jumps over the lazy dog. This sentence contains every letter of the alphabet."}
```

## Example: This Repo's Dataset

The included `train.jsonl` uses the **chat messages** format for a sentiment classification task. Each example has:
- A user message asking to review a product
- An assistant response classifying it as positive or negative with an explanation

```
User:      "Review this product: This product is amazing and works perfectly!"
Assistant: "This is a positive review. The customer expresses strong satisfaction..."
```

This is intentionally simple — 30 examples with short, single-turn conversations. For production fine-tuning, you should use:
- **Hundreds to thousands** of examples (minimum ~200 for noticeable behavior change)
- **Varied lengths** and complexity
- **Multi-turn conversations** where appropriate
- **Edge cases** and ambiguous examples
- A **system prompt** if your use case requires one

## Tips for Building Your Dataset

**Quality over quantity.** 500 high-quality, diverse examples beat 5,000 repetitive ones.

**Match your use case.** If you want the model to write code, your dataset should contain code examples. If you want it to classify support tickets, use support ticket examples.

**Balance your classes.** For classification tasks, include roughly equal numbers of each category. The included dataset has 15 positive and 15 negative examples.

**Include edge cases.** Add examples that are ambiguous, sarcastic, or contain mixed sentiment. These teach the model nuance.

**Keep formatting consistent.** Don't mix chat messages and instruction format in the same file. Pick one and stick with it.

**Test/train split.** Keep your test set separate and representative. Never include test examples in training data.

## Dataset Size Guidelines

| Model | Minimum | Recommended | Notes |
|-------|---------|-------------|-------|
| Qwen2.5-0.5B-Instruct | 10 | 200-1,000 | Smaller models learn faster from less data |
| Qwen3-32B | 10 | 500-5,000 | Larger models need more data to shift behavior |

These are rough guidelines. The optimal size depends on task complexity and how different the desired behavior is from the base model.
