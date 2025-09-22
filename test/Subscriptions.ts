import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import {Iris, Gateway, EmitterTest, ListenerTest, ListenerFailTest} from "../typechain-types";

describe("Iris with subscriptions Test", function () {
    let owner: Signer;
    let operator: Signer;
    let addr: Signer;
    let iris: Iris;
    let gateway: Gateway;
    let emitter: EmitterTest;
    let emitter2: EmitterTest;
    let listener: ListenerTest;
    let listener2: ListenerTest;
    let listener3: ListenerTest;
    let listener4: ListenerFailTest;

    beforeEach(async function () {
        [owner, operator, addr] = await ethers.getSigners();

        const irisFactory = await ethers.getContractFactory("Iris");
        iris = await irisFactory.connect(owner).deploy();
        await iris.deployed();

        const emitterTestFactory = await ethers.getContractFactory("EmitterTest");

        emitter = await emitterTestFactory.connect(addr).deploy();
        await emitter.deployed();

        emitter2 = await emitterTestFactory.connect(addr).deploy();
        await emitter2.deployed();

        const listenerTestFactory = await ethers.getContractFactory("ListenerTest");

        listener = await listenerTestFactory.connect(addr).deploy();
        await listener.deployed();

        listener2 = await listenerTestFactory.connect(owner).deploy();
        await listener2.deployed();

        listener3 = await listenerTestFactory.connect(owner).deploy();
        await listener3.deployed();

        listener4 = await listenerTestFactory.connect(owner).deploy();
        await listener4.deployed();
        
        const ownerAddress = await owner.getAddress();
        const operatorAddress = await operator.getAddress();
        
        await iris.connect(owner).setAuthorizedAdmin(ownerAddress, true);

        const paymentgatewayFactory = await ethers.getContractFactory("Gateway");
        gateway = await paymentgatewayFactory.connect(owner).deploy();
        await gateway.deployed();
        await gateway.connect(owner).setAuthorizedAdmin(ownerAddress, true);
        await gateway.connect(owner).setAuthorizedOperator(operatorAddress, true);

        await gateway.registerNetwork(iris.address, true, "1.0");
        await iris.connect(owner).setAuthorizedOperator(gateway.address, true);

    });
    describe("Plans, Subscriptions and usage", function () {
        /// test if a use can susbscribe  for 0.1 ETH
        it("Should subscribe for 0.1 ETH", async function () {  
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
        });

        it("Should subscribe for 0.1 ETH and create a channel", async function () {
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            const subscriberAddress = await addr.getAddress();
    
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted; 
        });

        it("Should Subscribe, create a channel and use it", async function(){
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;
            
            const tx2 = await gateway.connect(addr).setChannelStatus(iris.address, emitter.address, true);
            expect(tx2).not.be.reverted;

            //await emitter.testBroadcastWithData(iris.address, "testIrisEvent");

            //expect(await listener.getLastMessageWithData(emitter.address)).to.equal(true);
            //expect(await listener2.getLastMessageWithData(emitter.address)).to.equal(true);
        });
        it("Should fail to create a channel if not subscribed", async function(){
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 3);
            
            /// addr is not subscribed to the plan
            await expect(gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address])).to.be.revertedWithCustomError(gateway, "NotUsageLeft");
        });
        it("Should not be able to create more chanels than allowed", async function(){
            /// owner of Gateway contract creates a plan of 1 channel
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 1);

            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            /// addr creates a channel
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;

            /// addr tries to create a second channel
            await expect(gateway.connect(addr).createChannel(iris.address, emitter2.address, [listener3.address, listener4.address])).to.be.revertedWithCustomError(gateway, "NotUsageLeft");   
        });

        it("Should maintain the usage of a subscription if the plan is updated to increase usage", async function(){
            /// owner of Gateway contract creates a plan of 1 channel
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 1);

            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            /// addr creates a channel
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;

            /// addr tries to create a second channel
            await expect(gateway.connect(addr).createChannel(iris.address, emitter2.address, [listener3.address, listener4.address])).to.be.revertedWithCustomError(gateway, "NotUsageLeft");   
            
            /// owner of Gateway contract updates the plan to 2 channels
            await gateway.connect(owner).updatePlanChannelsQty("basic", 2);

            /// addr tries to create a second channel
            await expect(gateway.connect(addr).createChannel(iris.address, emitter2.address, [listener3.address, listener4.address])).to.be.revertedWithCustomError(gateway, "NotUsageLeft");
        });

        it("Should maintain the usage of a subscription if the plan is updated to decrease usage", async function(){
            /// owner of Gateway contract creates a plan of 1 channel
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 2);

            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            /// addr creates a channel
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;
    
            /// owner of Gateway contract updates the plan to 2 channels
            await gateway.connect(owner).updatePlanChannelsQty("basic", 1);
            

            /// addr creates a second channel
            const tx2 = await gateway.connect(addr).createChannel(iris.address, emitter2.address, [listener3.address, listener4.address]);
            expect(tx2).not.be.reverted;
            
        });

        it("Should allow to use the subscription if the plan is inactive", async function(){
            /// owner of Gateway contract creates a plan of 1 channel
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 2);

            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            /// addr creates a channel
            const tx = await gateway.connect(addr).createChannel(iris.address, emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;

            /// owner of Gateway contract updates the plan to 2 channels
            await gateway.connect(operator).updatePlanStatus("basic", false);

            /// addr creates a second channel
            const tx2 = await gateway.connect(addr).createChannel(iris.address, emitter2.address, [listener3.address, listener4.address]);
            expect(tx2).not.be.reverted;
        });
    });
});