# Deliver skill autoloads as a synthetic `autoload_skill` assistant + result.
# Not user messages (confusing), not system messages (hoisted on gufo/qwen3.8)
_: _: {
  skills-as-tool-calls = ./skills-as-tool-calls.ts;
}
