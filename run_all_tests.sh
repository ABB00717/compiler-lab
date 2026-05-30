#!/bin/bash
# Test runner for Delphi- parser
make -C src >/dev/null

echo "Running Delphi- Parser semantic verification..."
echo "================================================="

for f in test/*.del; do
    echo -n "Running $f: "
    output=$(./src/parser "$f" 2>&1)
    
    if echo "$output" | grep -q "Semantic Error"; then
        echo -e "\e[31m[FAILED / EXPECTED ERROR]\e[0m"
        echo "$output" | grep "Semantic Error" | sed 's/^/  /g'
    elif echo "$output" | grep -q "Error:"; then
        echo -e "\e[31m[SYNTAX ERROR]\e[0m"
        echo "$output" | grep "Error:" | sed 's/^/  /g'
    else
        echo -e "\e[32m[SUCCESS]\e[0m"
    fi
done
