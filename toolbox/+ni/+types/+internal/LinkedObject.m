classdef (Abstract) LinkedObject < handle
	properties (GetAccess = protected, SetAccess = private)
		parentObject
	end
	
	properties (Access = private, Transient)
		listeners		event.listener
	end
	
	methods
		function this = LinkedObject (parentObject)
			arguments
				parentObject	handle
			end
			
			this.parentObject = parentObject;
			this = ni.types.internal.LinkedObject.loadobj(this);
		end
		
		function delete (this)
			delete(this.listeners);
		end
	end
		
	methods (Access = protected, Sealed)
		function changeParentObject (this, parentObject)
			arguments
				this(1,1)		ni.types.internal.LinkedObject
				parentObject	handle
			end
			
			for i=1:length(this.listeners)
				this.listeners(i) = listener(parentObject, this.listeners(i).EventName, this.listeners(i).Callback);
			end
			this.parentObject = parentObject;
		end

		function listen (this, event, callback)
			this.listeners(end+1) = listener(this.parentObject, event, callback);
		end
	end
	
	methods (Static)
		function this = loadobj (this)
			this.listeners = listener(this.parentObject, 'ObjectBeingDestroyed', @this.parentDeletedCallback);
		end
	end
	
	methods (Access = private)
		function parentDeletedCallback(this, ~, ~)
			delete(this);
		end
	end
end
