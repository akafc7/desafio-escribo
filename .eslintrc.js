module.exports = {
    parser: '@typescript-eslint/parser',
    extends: ['eslint:recommended'],
    plugins: ['@typescript-eslint'],
    parserOptions: {
        ecmaVersion: 2020,
        sourceType: 'module',
    },
    rules: {
        '@typescript-eslint/no-unused-vars': [
            'error',
            { varsIgnorePattern: '^_', argsIgnorePattern: '^_' },
        ],
        '@typescript-eslint/explicit-function-return-type': 'warn',
        'prefer-const': 'error',
        'no-var': 'error',
        'no-unused-vars': 'off',
    },
};
