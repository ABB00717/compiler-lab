# Changes in Scanner and Parser

This document details the modifications made to the scanner and parser since the previous version. The primary focus of this version is transitioning from semantic validation to JVM bytecode generation for Jasmin assembly.

## Scanner Enhancements

The lexer has been updated to integrate terminal printing and support expanded operators:

* Visual Tracing and Token Logging
  Visual trace output is added for scanned tokens. The lexer now prints formatted brackets for keywords, string literals, and identifiers, which aligns with verification requirements.

* Modulo Operator Addition
  The modulo operator character `%` is now supported and mapped directly to the `MOD` token.

* Identifier Formatting and Case-Insensitivity
  Keyword matches convert matched names to uppercase before printing to standard output. Identifier strings are captured as `STR_LIT` and `ID` type values using refined string literal helpers.

* Comment Parsing Simplification
  Support for curly-brace style comments has been removed. The scanner now focuses strictly on nested `(* ... *)` block comments and double-slash `//` single-line comments.

## Parser and Code Generation Enhancements

The parser has transitioned from a syntax and semantic validation tool to a fully-featured code generator emitting Jasmin assembly:

* Bytecode Emitting Functions
  Added underlying functions to format and write JVM assembly instructions directly to target output streams.

* JVM Local Variable Register Mapping
  The variable allocation subsystem assigns sequential register offsets to local variables and procedure parameters. Local loads and stores translate directly to JVM instructions like `iload`, `istore`, `aload`, and `astore`.

* Global Variables to Static Fields
  Global declarations produce JVM static fields. Variable assignments translate to `putstatic` instructions, while variable reads use `getstatic` instructions.

* Stack-Based Expression Evaluation
  Expression grammar rules generate standard stack operations including addition, subtraction, multiplication, division, modulo, and bitwise logic.

* Type-Specific String Handling
  String variables are supported in both local and global scopes. The compiler allocates local references using `astore` and emits static references as `java.lang.String` fields.

* Control Flow Translation
  Conditionals and loop rules utilize a label stack and counter to generate conditional branch jumps. This translates constructs such as if-then-else, while, for, and repeat-until into robust jump targets.

* Subprograms and Execution Entry
  Procedures and functions establish structured JVM methods, including return paths and argument stack configurations. The main program block produces the class entry point and dynamically resolves the JVM class name from the program identifier.

* Built-in IO Integrations
  Standard Pascal writeln operations map directly to Java print stream invocations, supporting integers, booleans, and strings dynamically.
