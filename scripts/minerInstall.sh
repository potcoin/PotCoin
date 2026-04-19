#!/bin/bash
cd /home/$USER/
echo "###############################"
echo "#         Dependencies        #"		
echo "###############################"
echo ""
sudo apt-get update
sudo apt-get install git
sudo apt-get install libjansson-dev libssl-dev automake libcurl4-openssl-dev
echo ""
echo "###############################"
echo "#          Compiling          #"		
echo "###############################"
echo ""
echo "Now we begin the compilation....."
echo ""
git clone https://github.com/tpruvot/Cpuminer-multi.git
echo "Repository downloaded."
cd /home/$USER/Cpuminer-multi/
./build.sh
# Replace <YOUR_RPC_USER> / <YOUR_RPC_PASSWORD> with the values you set in ~/.PotCoin/PotCoin.conf
# PotCoin uses PoW for the first 500 blocks only (LAST_POW_BLOCK), then switches to Proof-of-Stake.
./cpuminer -a x13 -o 127.0.0.1:16421 -u <YOUR_RPC_USER> -p <YOUR_RPC_PASSWORD>




