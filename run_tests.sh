#!/bin/bash

# Build the compiler
echo "Building the compiler..."
cd src
make clean && make
if [ $? -ne 0 ]; then
    echo "Error: Compiler build failed!"
    exit 1
fi
cd ..

echo "-----------------------------------------------"
echo "Starting test suite..."
echo "-----------------------------------------------"

PASS_COUNT=0
FAIL_COUNT=0

# List of valid execution tests
VALID_TESTS=(
    "test/core_hello.del"
    "test/core_sample.del"
    "test/algo_fibonacci.del"
    "test/algo_summation.del"
    "test/codegen_simple_arith.del"
    "test/codegen_simple_control.del"
    "test/codegen_simple_subprogram.del"
)

# Run valid execution tests
for test_file in "${VALID_TESTS[@]}"; do
    if [ ! -f "$test_file" ]; then
        continue
    fi
    
    echo "Running execution test: $test_file"
    
    # Compile
    ./src/parser < "$test_file" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAIL] Compilation failed!"
        ((FAIL_COUNT++))
        continue
    fi
    
    # Extract class name from path or contents
    filename=$(basename -- "$test_file")
    classname="${filename%.*}"
    # Simple heuristic to match Pascal casing or class name
    if [ "$classname" == "core_hello" ]; then classname="entryPoint"; fi
    if [ "$classname" == "core_sample" ]; then classname="logicModule"; fi
    if [ "$classname" == "algo_fibonacci" ]; then classname="sequenceGen"; fi
    if [ "$classname" == "algo_summation" ]; then classname="accumulationLoop"; fi
    if [ "$classname" == "codegen_simple_arith" ]; then classname="simpleArith"; fi
    if [ "$classname" == "codegen_simple_control" ]; then classname="simpleControl"; fi
    if [ "$classname" == "codegen_simple_subprogram" ]; then classname="simpleSubprogram"; fi
    
    j_file="${classname}.j"
    class_file="${classname}.class"
    
    if [ ! -f "$j_file" ]; then
        echo "  [FAIL] Java assembly file $j_file was not generated!"
        ((FAIL_COUNT++))
        continue
    fi
    
    # Assemble
    ./javaa/javaa "$j_file" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAIL] Assembly with javaa failed!"
        rm -f "$j_file"
        ((FAIL_COUNT++))
        continue
    fi
    
    # Run
    echo "  [RUNNING] Output:"
    java "$classname"
    if [ $? -eq 0 ]; then
        echo "  [PASS]"
        ((PASS_COUNT++))
    else
        echo "  [FAIL] JVM execution failed!"
        ((FAIL_COUNT++))
    fi
    
    # Clean up generated artifacts
    rm -f "$j_file" "$class_file"
    echo "-----------------------------------------------"
done

# List of semantic violation tests (should report errors)
SEMANTIC_FAIL_TESTS=(
    "test/fail_constant_mutation.del"
    "test/fail_duplicate_symbol.del"
    "test/fail_symbol_undefined.del"
    "test/fail_assignment_type.del"
)

for test_file in "${SEMANTIC_FAIL_TESTS[@]}"; do
    if [ ! -f "$test_file" ]; then
        continue
    fi
    
    echo "Running semantic violation test: $test_file (should report error)"
    
    # Compile
    ERR_OUT=$(./src/parser < "$test_file" 2>&1)
    if echo "$ERR_OUT" | grep -iq "Error"; then
        echo "  [PASS] Successfully caught semantic error:"
        echo "$ERR_OUT" | grep -i "Error" | sed 's/^/    /'
        ((PASS_COUNT++))
    else
        echo "  [FAIL] Did not report expected semantic error!"
        ((FAIL_COUNT++))
    fi
    echo "-----------------------------------------------"
done

echo "Test Summary:"
echo "  Passed: $PASS_COUNT"
echo "  Failed: $FAIL_COUNT"

if [ $FAIL_COUNT -eq 0 ]; then
    echo "All tests passed successfully!"
    exit 0
else
    echo "Some tests failed."
    exit 1
fi
