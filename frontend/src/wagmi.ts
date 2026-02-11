import { http, createConfig } from 'wagmi'
import { foundry, sepolia } from 'wagmi/chains'
import { injected } from 'wagmi/connectors'

const chainMode = (import.meta.env.VITE_CHAIN_MODE || 'sepolia').toLowerCase()
const activeChain = chainMode === 'local' ? foundry : sepolia
const defaultRpcUrl = chainMode === 'local'
  ? 'http://127.0.0.1:8545'
  : 'https://ethereum-sepolia-rpc.publicnode.com'

export const config = createConfig({
  chains: [activeChain],
  connectors: [injected()],
  transports: {
    [activeChain.id]: http(import.meta.env.VITE_RPC_URL || defaultRpcUrl),
  },
})
