"""The former ComfyUI/Qwen facility generator is retired.

Facility candidates are now created with ChatGPT ImageGen and registered in
mockups/art_candidates/vc12_chatgpt_v1. This stub prevents the old Qwen/LoRA
workflow from being run accidentally. It does not create runtime assets.
"""
import sys


def main() -> int:
    print(
        "Facility generation via ComfyUI/Qwen Image has been retired. "
        "Use ChatGPT ImageGen, then register review-only candidates under "
        "mockups/art_candidates/vc12_chatgpt_v1. See its README.md."
    )
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
