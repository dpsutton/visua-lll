// Director-owned. Workers: do not edit.
// Swift Testing exports its own `Issue` and `Comment`; these module-level aliases make the
// unqualified names mean the LLLCore types in every test file of this target.
import LLLCore

typealias Issue = LLLCore.Issue
typealias Comment = LLLCore.Comment
