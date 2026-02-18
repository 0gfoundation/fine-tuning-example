"""
Post-training inference script for 0G fine-tuned LoRA adapter.

Prerequisites:
    pip install torch transformers peft accelerate

Usage:
    python scripts/inference.py

    Or with a custom adapter path:
    python scripts/inference.py --adapter ./models/lora_adapter/output_model
"""

import argparse
from transformers import AutoModelForCausalLM, AutoTokenizer
from peft import PeftModel
import torch


def load_model(adapter_path: str):
    base_model_name = "Qwen/Qwen2.5-0.5B-Instruct"

    print(f"Loading base model: {base_model_name}")
    base_model = AutoModelForCausalLM.from_pretrained(
        base_model_name,
        torch_dtype=torch.bfloat16,
        device_map="auto",
    )

    print(f"Loading LoRA adapter: {adapter_path}")
    model = PeftModel.from_pretrained(base_model, adapter_path)
    tokenizer = AutoTokenizer.from_pretrained(adapter_path)

    return model, tokenizer


def generate(model, tokenizer, prompt: str, max_new_tokens: int = 256):
    messages = [{"role": "user", "content": prompt}]
    text = tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
    inputs = tokenizer(text, return_tensors="pt").to(model.device)

    with torch.no_grad():
        outputs = model.generate(
            **inputs,
            max_new_tokens=max_new_tokens,
            do_sample=True,
            temperature=0.7,
            top_p=0.9,
        )

    response = tokenizer.decode(outputs[0][inputs["input_ids"].shape[1]:], skip_special_tokens=True)
    return response


def main():
    parser = argparse.ArgumentParser(description="Test fine-tuned 0G model")
    parser.add_argument(
        "--adapter",
        default="./models/lora_adapter/output_model",
        help="Path to the LoRA adapter directory",
    )
    args = parser.parse_args()

    model, tokenizer = load_model(args.adapter)

    test_prompts = [
        "Review this product: Absolutely wonderful experience from start to finish.",
        "Review this product: Broke within a week of normal use.",
        "Review this product: Great value for money and excellent build quality.",
    ]

    print("\n" + "=" * 60)
    print("Testing fine-tuned model")
    print("=" * 60)

    for prompt in test_prompts:
        print(f"\nPrompt: {prompt}")
        response = generate(model, tokenizer, prompt)
        print(f"Response: {response}")
        print("-" * 40)


if __name__ == "__main__":
    main()
