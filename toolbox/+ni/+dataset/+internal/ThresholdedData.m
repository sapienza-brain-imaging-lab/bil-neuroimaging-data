classdef ThresholdedData < data.view.DataView
	properties (GetAccess = public, Dependent, AbortSet)
		threshold(1,1)			double {mustBeReal}
		minClusterExtent(1,1)	double {mustBeInteger, mustBeNonnegative}
		extrapolate(1,1)		logical
	end
	
	properties (Access = private)
		dataset
		prThreshold				= -Inf
		prMinExtent				= 0
		prExtrapolate			= false
	end
	
	properties (Access = private, Transient)
		thresholdedData			= []
		clusterization			= []
	end
	
	methods
		function threshold = get.threshold (this)
			threshold = this.prThreshold;
		end
		
		function set.threshold (this, threshold)
			this.prThreshold = threshold;
			dataChanged(this);
		end
		
		function minExtent = get.minClusterExtent (this)
			minExtent = this.prMinExtent;
		end
		
		function set.minClusterExtent (this, minExtent)
			this.prMinExtent = minExtent;
			dataChanged(this);
		end
		
		function extrapolate = get.extrapolate (this)
			extrapolate = this.prExtrapolate;
		end
		
		function set.extrapolate (this, extrapolate)
			this.prExtrapolate = extrapolate;
			dataChanged(this);
		end
	end
	
	methods (Access = protected)
		function this = initialize (this, dataset, threshold, arg)
			arguments
				this						ni.dataset.internal.ThresholdedData
				dataset(1,1)				ni.dataset.Dataset
				threshold(1,1)				double {mustBeReal, mustBeNonNan} = -Inf
				arg.minClusterExtent(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
				arg.extrapolate(1,1)		logical = false
			end
			
			assert(dataset.data == this.dataSource, 'You must pass the dataset as the second argument and its data as the first.');
			this.dataset = dataset;
			if dataset.isLabel
				error('You cannot threshold label data.');
			end
			
			this.prThreshold	= threshold;
			this.prMinExtent	= arg.minClusterExtent;
			this.prExtrapolate	= arg.extrapolate;
			this.readOnly		= true;
			addlistener(this, 'DataChanged', @this.onDataChanged);
		end
		
		function data = getData (this, subs)
			if isempty(this.thresholdedData)
				performThresholding(this);
			end
			data = this.thresholdedData(subs{:});
		end
	end
	
	methods (Access = private)
		function onDataChanged (this, ~, ~)
			this.thresholdedData = [];
		end
		
		function performThresholding (this)
			this.thresholdedData = value(this.dataset.data);
			extrapValue = getExtrapolationValue(this);
			
			if hasBrainModel(this.dataset) && this.prMinExtent > 0
				if isempty(this.clusterization)
					this.clusterization = this.dataset.clusterization( ...
						'threshold',			this.prThreshold, ...
						'minClusterExtent',		this.prMinExtent);
				else
					this.clusterization.threshold = this.prThreshold;
					this.clusterization.minClusterExtent = this.prMinExtent;
				end
				mask = this.clusterization.clusterMap > 0;
			else
				mask = this.thresholdedData > this.prThreshold;
			end
			
			this.thresholdedData(~mask) = extrapValue;
		end
		
		function extrapValue = getExtrapolationValue (this)
			if this.prExtrapolate
				if this.prThreshold == -Inf
					nanThreshold = min(this.thresholdedData(:));
				else
					nanThreshold = this.prThreshold;
				end
				if nanThreshold < 0
					extrapValue = nanThreshold - 1e-5;
				else
					extrapValue = 0;
				end
			else
				extrapValue = NaN;
			end
		end
	end
end
