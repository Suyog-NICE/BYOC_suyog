# AI Insights Images

This directory contains images used in Pillar 3 (AI Insights) of the dx-claude presentation.

## Required Images

Place the following images in this directory:

### Context Window & Token Management (Slide: Context Window & Token Management)
1. **ai-context-beats-training.png** - Visual showing how context beats training data
2. **ai-repetition-beats-logic.png** - Visual showing how repetition beats logic

### Chain of Thought Decoupling (Slide: Chain of Thought Decoupling)
3. **ai-correct-vs-supported-answers.png** - Shows AI doesn't necessarily read evidence
4. **ai-faithfulness-gap.png** - Illustrates the "AI Faithfulness Gap"
5. **ai-cot-is-post-hoc-rendering-layer.png** - Shows CoT as post-hoc rendering
6. **ai-cot-the-paint-over-the-crack.png** - Illustrates CoT as "paint over the cracks"

## Image Requirements

- **Format:** PNG (preferred) or JPG
- **Size:** Recommended width 800-1200px for optimal display
- **Aspect Ratio:** 16:9 or 4:3 recommended for presentation slides
- **Background:** Transparent or dark backgrounds work best with the theme

## Current Status

Currently, placeholder files exist to allow the build to succeed. Replace these with actual images from your scientific research sources.

## References

The images should illustrate concepts from the YouTube videos linked in the "Further Learning" slide:
1. https://www.youtube.com/watch?v=0ezdBcdY3bc - Chain of Thought Reasoning
2. https://www.youtube.com/watch?v=Z1dOSop6KbM - Context Window Limitations
3. https://www.youtube.com/watch?v=O9HxArmWChs - Hallucination Patterns

## Testing Images Locally

After adding images:
```bash
cd /home/jiri-bok/projects/dx-claude/docs/getting-started
npm run dev
```

Navigate to slides 14-15 (Pillar 3) to see your images rendered.
