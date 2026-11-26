"""The former ComfyUI VC-12 normalizer is retired.

It stretched candidate images to target dimensions, which conflicts with the
asset specification's aspect-ratio requirement. Use a reviewed crop/pad/reposition
workflow for ChatGPT ImageGen candidates; never register its output as runtime
art without the VC-12 visual and rights gates.
"""
import sys


def main() -> int:
    print(
        "This legacy normalizer is retired because it used non-uniform resizing. "
        "See mockups/art_candidates/vc12_chatgpt_v1/README.md."
    )
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
